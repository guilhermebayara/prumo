import Foundation
import Regras

// Gravação da saída e o cuidado com os originais. Este é o ponto de erro caro do Prumo: tudo aqui
// passa pela revisão de outra família (docs/revisoes/originais.md).
//
// A ordem é sempre a mesma, para que o original só mude depois de existir uma saída conferida:
//   1. codifica em memória;
//   2. grava num arquivo temporário escondido na pasta da saída, sem sobrescrever nada;
//   3. confere o temporário: abre como imagem, no formato e nas medidas esperadas;
//   4. só então mexe no original (Lixeira ou troca no lugar) e dá o nome final à saída.
// Qualquer falha antes do passo 4 apaga o temporário e deixa o original como estava.

public enum DestinoDoOriginal: Sendable, Hashable {
    /// O original ficou onde estava, sem mudança.
    case intacto
    /// O original foi para a Lixeira; a URL é onde ele está lá, quando o sistema informa.
    case naLixeira(URL?)
    /// A saída ocupou o lugar do original, com o mesmo nome.
    case sobrescrito
}

public struct Gravado: Sendable, Hashable {
    public let saida: URL
    public let bytes: Int64
    public let original: DestinoDoOriginal
}

public enum Gravacao {
    /// Cria a pasta nova ao lado do lote ("Prontos", "Prontos 2"...), sem usar uma que já exista.
    public static func criarPastaNova(em pasta: URL, idioma: Idioma) throws(ErroDoPrumo) -> URL {
        let fm = FileManager.default
        for _ in 0..<50 {
            let existentes = Set((try? fm.contentsOfDirectory(atPath: pasta.path)) ?? [])
            let url = pasta.appendingPathComponent(NomesDeSaida.pastaNova(existentes: existentes, idioma), isDirectory: true)
            do {
                try fm.createDirectory(at: url, withIntermediateDirectories: false)
            } catch let erro as CocoaError where erro.code == .fileWriteFileExists {
                continue
            } catch {
                throw .outro(error.localizedDescription)
            }
            // Sem a marca, soltar a pasta de novo traria as saídas para o lote. A pasta acabou de
            // ser criada e está vazia, então sai do caminho.
            do {
                try Entrada.marcar(url)
            } catch {
                try? fm.removeItem(at: url)
                throw .naoGravou
            }
            return url
        }
        throw .naoGravou
    }

    /// Converte um arquivo e cuida do original conforme a escolha do lote.
    public static func converter(_ origem: URL, ficha: FichaDeImagem, ajustes: AjustesDeImagem,
                                 originais: Originais, pastaNova: URL?,
                                 gravaveis: Set<FormatoDeImagem> = Imagem.gravaveis) throws(ErroDoPrumo) -> Gravado {
        try converter(origem, ficha: ficha, ajustes: ajustes, originais: originais, pastaNova: pastaNova,
                      gravaveis: gravaveis, disco: .real)
    }

    /// O mesmo, com as operações de disco trocáveis para os testes simularem falhas.
    static func converter(_ origem: URL, ficha: FichaDeImagem, ajustes: AjustesDeImagem,
                          originais: Originais, pastaNova: URL?,
                          gravaveis: Set<FormatoDeImagem>, disco: Disco) throws(ErroDoPrumo) -> Gravado {
        let fm = FileManager.default
        let formato = ajustes.formatoDeSaida(para: ficha.formato)

        // 0. Quem é o original agora. Se ele mudar até a troca, nada acontece com ele.
        guard let identidade = Identidade(origem), identidade.bytes == ficha.bytes else { throw .originalMudou }

        // 1. Em memória.
        let dados = try Imagem.codificar(origem, ficha: ficha, ajustes: ajustes, gravaveis: gravaveis)

        let pasta: URL
        switch originais {
        case .pastaNova:
            guard let pastaNova else { throw .naoGravou }
            pasta = pastaNova
        case .lixeira, .sobrescrever:
            pasta = origem.deletingLastPathComponent()
        }
        let nomeDesejado = NomesDeSaida.nome(original: origem.lastPathComponent, formato: formato)

        // 2. Temporário escondido, na pasta da saída. O nome leva um UUID novo, então o que
        // existir nesse caminho depois de uma falha só pode ser pedaço desta gravação.
        let temporario = pasta.appendingPathComponent(
            NomesDeSaida.temporario(identificador: UUID().uuidString, extensao: formato.extensao))
        func descartar() { try? fm.removeItem(at: temporario) }
        do {
            try disco.escrever(dados, temporario)
        } catch {
            descartar()
            throw .naoGravou
        }

        // 3. Conferência: o disco guardou exatamente estes bytes, e eles abrem como imagem inteira.
        let esperado = min(ficha.maiorLado, ajustes.ladoMaximo ?? ficha.maiorLado)
        guard Imagem.conferir(temporario, dados: dados, formato: formato, maiorLado: esperado) else {
            descartar()
            throw .conferenciaFalhou
        }
        copiarDatas(de: origem, para: temporario)
        let bytes = Int64(dados.count)

        // 4. O original.
        return try assentar(temporario, origem: origem, identidade: identidade, originais: originais,
                            pasta: pasta, nome: nomeDesejado, bytes: bytes, disco: disco)
    }

    /// O passo 4, comum a imagem e vídeo: a saída conferida está em `temporario`, na pasta da
    /// saída. Só agora o original muda, e só se ainda for o mesmo arquivo lido. Qualquer falha
    /// descarta o temporário e devolve o original ao lugar.
    static func assentar(_ temporario: URL, origem: URL, identidade: Identidade, originais: Originais,
                         pasta: URL, nome nomeDesejado: String, bytes: Int64, disco: Disco) throws(ErroDoPrumo) -> Gravado {
        let fm = FileManager.default
        func descartar() { try? fm.removeItem(at: temporario) }

        // Antes de mexer no original, confere de novo que é o mesmo arquivo lido.
        if originais != .pastaNova, Identidade(origem) != identidade {
            descartar()
            throw .originalMudou
        }
        switch originais {
        case .pastaNova:
            do {
                let saida = try moverParaNomeLivre(temporario, pasta: pasta, nome: nomeDesejado, mover: disco.mover)
                return Gravado(saida: saida, bytes: bytes, original: .intacto)
            } catch {
                descartar()
                throw .naoGravou
            }

        case .sobrescrever where NomesDeSaida.mesmoNome(nomeDesejado, origem.lastPathComponent):
            // Troca atômica no lugar: o original só some quando a saída já ocupa o nome.
            do {
                let saida = try disco.trocar(origem, temporario) ?? origem
                return Gravado(saida: saida, bytes: bytes, original: .sobrescrito)
            } catch {
                descartar()
                if fm.fileExists(atPath: origem.path) { throw .naoGravou }
                // O sistema pode ter tirado o original do lugar e dito onde o deixou.
                let deslocado = (error as NSError).userInfo["NSFileOriginalItemLocationKey"] as? URL
                if let deslocado, (try? disco.mover(deslocado, origem)) != nil { throw .naoGravou }
                throw .originalForaDoLugar(deslocado?.path ?? origem.path)
            }

        case .lixeira, .sobrescrever:
            // Sobrescrever com troca de formato também manda o original para a Lixeira: nunca
            // apagamos sem volta um arquivo que a saída não substituiu no mesmo nome.
            let naLixeira: URL?
            do {
                naLixeira = try disco.paraLixeira(origem)
            } catch {
                descartar()
                throw .lixeiraFalhou
            }
            do {
                let saida = try moverParaNomeLivre(temporario, pasta: pasta, nome: nomeDesejado, mover: disco.mover)
                return Gravado(saida: saida, bytes: bytes, original: .naLixeira(naLixeira))
            } catch {
                // Devolve o original da Lixeira e descarta a saída. Se ele não voltar, o erro diz
                // onde ele está.
                descartar()
                guard let naLixeira else { throw .originalForaDoLugar(origem.path) }
                do {
                    try disco.mover(naLixeira, origem)
                } catch {
                    throw .originalForaDoLugar(naLixeira.path)
                }
                throw .naoGravou
            }
        }
    }

    /// Converte um vídeo pelo perfil de tela e cuida do original como na imagem. O ffmpeg grava
    /// direto no temporário; o resto do caminho é o mesmo.
    public static func converterVideo(_ origem: URL, ficha: FichaDeVideo, ajustes: AjustesDeVideo,
                                      originais: Originais, pastaNova: URL?,
                                      progresso: (Double) -> Void = { _ in }) throws(ErroDoPrumo) -> Gravado {
        try converterVideo(origem, ficha: ficha, ajustes: ajustes, originais: originais, pastaNova: pastaNova,
                           disco: .real, progresso: progresso)
    }

    /// `antesDaTroca` roda logo antes do ponto sem volta; os testes usam para chegar ali com a
    /// tarefa cancelada.
    static func converterVideo(_ origem: URL, ficha: FichaDeVideo, ajustes: AjustesDeVideo,
                               originais: Originais, pastaNova: URL?, disco: Disco,
                               antesDaTroca: () -> Void = {},
                               progresso: (Double) -> Void) throws(ErroDoPrumo) -> Gravado {
        let fm = FileManager.default
        guard let identidade = Identidade(origem), identidade.bytes == ficha.bytes else { throw .originalMudou }
        let motivos = RaioX.avaliar(ficha, ajustes, extensao: origem.pathExtension).motivos
        let soRecipiente = ComandoDeVideo.soRecipiente(motivos)

        let pasta: URL
        switch originais {
        case .pastaNova:
            guard let pastaNova else { throw .naoGravou }
            pasta = pastaNova
        case .lixeira, .sobrescrever:
            pasta = origem.deletingLastPathComponent()
        }
        let nomeDesejado = NomesDeSaida.nome(original: origem.lastPathComponent, extensao: AjustesDeVideo.extensao)

        // Temporário escondido com UUID novo: o ffmpeg grava com -n, então nunca escreve por cima
        // de nada.
        let temporario = pasta.appendingPathComponent(
            NomesDeSaida.temporario(identificador: UUID().uuidString, extensao: AjustesDeVideo.extensao))
        func descartar() { try? fm.removeItem(at: temporario) }
        do {
            try Video.codificar(origem, para: temporario, ficha: ficha, ajustes: ajustes, motivos: motivos,
                                progresso: progresso)
        } catch {
            descartar()
            throw error
        }
        guard Video.conferir(temporario, original: ficha, ajustes: ajustes, soRecipiente: soRecipiente) else {
            descartar()
            // Parar durante a conferência também encerra o ffmpeg dela: a saída é descartada do
            // mesmo jeito, e o original nunca foi tocado.
            throw Task.isCancelled ? .paradoNoMeio : .conferenciaFalhou
        }
        copiarDatas(de: origem, para: temporario)
        let bytes = Int64((try? temporario.resourceValues(forKeys: [.fileSizeKey]))?.fileSize ?? 0)
        // O ponto sem volta é a troca com o original. Um Parar que chega até aqui ganha: a saída
        // conferida é descartada e o original fica. Depois daqui, a troca vai até o fim, como na
        // imagem.
        antesDaTroca()
        if Task.isCancelled {
            descartar()
            throw .paradoNoMeio
        }
        return try assentar(temporario, origem: origem, identidade: identidade, originais: originais,
                            pasta: pasta, nome: nomeDesejado, bytes: bytes, disco: disco)
    }

    /// Copia um arquivo no prumo para a pasta nova, com nome livre. O original não muda.
    public static func copiarIntacto(_ origem: URL, para pasta: URL) throws(ErroDoPrumo) -> URL {
        let fm = FileManager.default
        for _ in 0..<50 {
            let existentes = Set((try? fm.contentsOfDirectory(atPath: pasta.path)) ?? [])
            let destino = pasta.appendingPathComponent(NomesDeSaida.livre(origem.lastPathComponent, existentes: existentes))
            do {
                try fm.copyItem(at: origem, to: destino)
                return destino
            } catch let erro as CocoaError where erro.code == .fileWriteFileExists {
                continue
            } catch {
                throw .naoGravou
            }
        }
        throw .naoGravou
    }

    /// Dá ao arquivo um nome livre na pasta. Nunca sobrescreve: se outro arquivo ocupar o nome no
    /// meio do caminho, tenta o próximo.
    static func moverParaNomeLivre(_ arquivo: URL, pasta: URL, nome: String,
                                   mover: (URL, URL) throws -> Void = Disco.real.mover) throws -> URL {
        let fm = FileManager.default
        for _ in 0..<50 {
            let existentes = Set((try? fm.contentsOfDirectory(atPath: pasta.path)) ?? [])
            let destino = pasta.appendingPathComponent(NomesDeSaida.livre(nome, existentes: existentes))
            do {
                try mover(arquivo, destino)
                return destino
            } catch let erro as CocoaError where erro.code == .fileWriteFileExists {
                continue
            }
        }
        throw CocoaError(.fileWriteFileExists)
    }

    /// Mantém as datas de criação e de modificação do original na saída (receita Memórias).
    static func copiarDatas(de origem: URL, para destino: URL) {
        let fm = FileManager.default
        guard let atributos = try? fm.attributesOfItem(atPath: origem.path) else { return }
        var datas: [FileAttributeKey: Any] = [:]
        if let criacao = atributos[.creationDate] { datas[.creationDate] = criacao }
        if let modificacao = atributos[.modificationDate] { datas[.modificationDate] = modificacao }
        try? fm.setAttributes(datas, ofItemAtPath: destino.path)
    }
}

/// As operações de disco da troca com o original. Os testes trocam uma delas por uma que falha.
struct Disco: Sendable {
    var escrever: @Sendable (Data, URL) throws -> Void
    var paraLixeira: @Sendable (URL) throws -> URL?
    var mover: @Sendable (URL, URL) throws -> Void
    var trocar: @Sendable (URL, URL) throws -> URL?

    static let real = Disco(
        escrever: { dados, url in try dados.write(to: url, options: .withoutOverwriting) },
        paraLixeira: { url in
            var resultado: NSURL?
            try FileManager.default.trashItem(at: url, resultingItemURL: &resultado)
            return resultado as URL?
        },
        mover: { de, para in try FileManager.default.moveItem(at: de, to: para) },
        trocar: { original, novo in try FileManager.default.replaceItemAt(original, withItemAt: novo) }
    )
}

/// O que identifica o arquivo lido: o mesmo inode, o mesmo tamanho, a mesma data de modificação e
/// a mesma data de alteração (ctime). A data de modificação pode ser reposta por quem edita; a de
/// alteração, não: qualquer escrita ou troca de atributo a move.
struct Identidade: Equatable {
    let volume: Int32
    let inode: UInt64
    let bytes: Int64
    let modificacao: timespec
    let alteracao: timespec

    init?(_ url: URL) {
        var info = stat()
        guard lstat(url.path, &info) == 0, info.st_mode & S_IFMT == S_IFREG else { return nil }
        volume = info.st_dev
        inode = info.st_ino
        bytes = Int64(info.st_size)
        modificacao = info.st_mtimespec
        alteracao = info.st_ctimespec
    }

    static func == (a: Identidade, b: Identidade) -> Bool {
        a.volume == b.volume && a.inode == b.inode && a.bytes == b.bytes
            && a.modificacao.tv_sec == b.modificacao.tv_sec && a.modificacao.tv_nsec == b.modificacao.tv_nsec
            && a.alteracao.tv_sec == b.alteracao.tv_sec && a.alteracao.tv_nsec == b.alteracao.tv_nsec
    }
}
