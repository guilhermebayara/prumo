import CryptoKit
import Darwin
import Foundation
import Regras
import Synchronization

// Gravação da saída e o cuidado com os originais. Este é o ponto de erro caro do Prumo: tudo aqui
// passa pela revisão de outra família (docs/revisoes/originais.md).
//
// A ordem é sempre a mesma, para que o original só mude depois de existir uma saída conferida:
//   1. codifica (a imagem em memória, o vídeo pelo ffmpeg);
//   2. grava num arquivo temporário escondido na pasta da saída, sem sobrescrever nada;
//   3. confere o temporário: abre inteiro, no formato e nas medidas esperadas;
//   4. só então mexe no original (Lixeira ou troca no lugar) e dá o nome final à saída.
// Antes do passo 4, uma falha deixa o original como estava. Só se descarta o temporário identificado.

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
        let formato = ajustes.formatoDeSaida(para: ficha.formato)

        // 0. Quem é o original agora. Se ele mudar até a troca, nada acontece com ele.
        let reserva = try Reservas.usar(origem, ficha: ficha, escrita: originais != .pastaNova)
        defer { Reservas.liberar(reserva) }
        guard let versao = ficha.versao else { throw .originalMudou }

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

        // 2. Escreve no arquivo que a gravação criou com exclusividade.
        let trabalho = try Temporario(em: pasta, extensao: formato.extensao)
        let temporario = trabalho.url
        func descartar() { trabalho.descartar() }
        do {
            try disco.escrever(dados, trabalho.arquivo)
        } catch {
            descartar()
            throw .naoGravou
        }

        // 3. Conferência: o disco guardou exatamente estes bytes, e eles abrem como imagem inteira.
        // As datas vão antes, para que a versão anotada do temporário seja a que chega ao passo 4.
        guard trabalho.noLugar else {
            descartar()
            throw .conferenciaFalhou
        }
        copiarDatas(de: origem, para: temporario)
        let esperado = min(ficha.maiorLado, ajustes.ladoMaximo ?? ficha.maiorLado)
        guard let lida = VersaoDoArquivo(temporario),
              Imagem.conferir(temporario, dados: dados, formato: formato, maiorLado: esperado),
              VersaoDoArquivo(temporario) == lida else {
            descartar()
            throw .conferenciaFalhou
        }
        let bytes = Int64(dados.count)

        // 4. O original.
        return try publicar(trabalho, conferido: lida, origem: origem, versao: versao, originais: originais,
                            pasta: pasta, nome: nomeDesejado, bytes: bytes,
                            assinatura: Data(SHA256.hash(data: dados)), disco: disco)
    }

    /// O passo 4, comum a imagem e vídeo. A saída conferida está no temporário, na pasta da saída,
    /// `conferido` é a versão dele que a conferência leu e `assinatura` o SHA-256 desses bytes. Só
    /// agora o original muda, e só se ainda for o arquivo lido e o temporário ainda for o conferido.
    static func publicar(_ trabalho: Temporario, conferido: VersaoDoArquivo, origem: URL,
                                 versao: VersaoDoArquivo, originais: Originais, pasta: URL,
                                 nome nomeDesejado: String, bytes: Int64,
                                 assinatura: Data, disco: Disco) throws(ErroDoPrumo) -> Gravado {
        let temporario = trabalho.url
        func descartar() { trabalho.descartar() }
        func temporarioConfere() -> Bool { trabalho.noLugar && VersaoDoArquivo(temporario) == conferido }
        // Depois da troca, o arquivo publicado ainda tem o tamanho conferido. Pega o temporário
        // mexido no instante entre a última conferência e a operação no volume. Só o tamanho: a
        // troca no lugar copia as datas do original e o exFAT copia em vez de renomear.
        func publicadoConfere(_ url: URL) -> Bool { VersaoDoArquivo(url)?.bytes == conferido.bytes }

        // Antes de mexer no original, confere de novo que é o mesmo arquivo lido, que a saída é a
        // que foi conferida e que ninguém pediu para parar.
        if VersaoDoArquivo(origem) != versao {
            descartar()
            throw .originalMudou
        }
        guard temporarioConfere() else {
            descartar()
            throw .conferenciaFalhou
        }
        if Parada.pedida {
            descartar()
            throw .paradoNoMeio
        }
        switch originais {
        case .pastaNova:
            do {
                let saida = try moverParaNomeLivre(temporario, pasta: pasta, nome: nomeDesejado, mover: disco.mover,
                                                   conferir: { Recuperacao.assinatura($0) == assinatura })
                guard publicadoConfere(saida) else {
                    // O original não mudou. Nada é apagado: o nome pode já ser de outro app. O erro
                    // diz onde ficou o arquivo que não confere, para a pessoa olhar.
                    throw ErroDoPrumo.saidaNaoConfere(saida.path)
                }
                return Gravado(saida: saida, bytes: bytes, original: .intacto)
            } catch let erro as ErroDoPrumo {
                throw erro
            } catch {
                descartar()
                throw .naoGravou
            }

        case .sobrescrever where NomesDeSaida.mesmoNome(nomeDesejado, origem.lastPathComponent):
            // Troca atômica no lugar: o original só some quando a saída já ocupa o nome.
            let saida: URL
            do {
                saida = try disco.trocar(origem, temporario) ?? origem
            } catch {
                // A URL de trabalho pode agora conter o único original.
                let deslocado = (error as NSError).userInfo["NSFileOriginalItemLocationKey"] as? URL
                if let deslocado, !Recuperacao.ausente(deslocado) {
                    if Recuperacao.ausente(origem), (try? disco.mover(deslocado, origem)) != nil {
                        descartar()
                        throw .naoGravou
                    }
                    if deslocado.standardizedFileURL != temporario.standardizedFileURL { descartar() }
                    throw .originalForaDoLugar(deslocado.path)
                }
                if VersaoDoArquivo(origem) == versao {
                    descartar()
                    throw error is CancellationError ? .paradoNoMeio : .naoGravou
                }
                // Sem confirmação do volume, preserve as duas localizações para inspeção.
                throw .trocaIncerta(origem.path, temporario.path)
            }
            // Com permuta, o que saiu do nome está agora no caminho do temporário.
            if let saiu = VersaoDoArquivo(temporario) {
                guard saiu.mesmoArquivo(versao) else {
                    // Outro app salvou neste caminho depois da conferência: o arquivo dele volta.
                    guard renamex_np(temporario.path, origem.path, UInt32(RENAME_SWAP)) == 0 else {
                        throw .trocaIncerta(origem.path, temporario.path)
                    }
                    descartar()
                    throw .originalMudou
                }
                guard publicadoConfere(origem) else {
                    // A saída mudou no instante da troca: o original, que está no temporário, volta.
                    guard renamex_np(temporario.path, origem.path, UInt32(RENAME_SWAP)) == 0 else {
                        throw .trocaIncerta(origem.path, temporario.path)
                    }
                    descartar()
                    throw .conferenciaFalhou
                }
                trabalho.descartarOriginalPermutado(saiu)
            } else if !publicadoConfere(origem) {
                // Sem permuta (exFAT), o original já não existe para voltar.
                throw .trocaIncerta(origem.path, temporario.path)
            }
            return Gravado(saida: saida, bytes: bytes, original: .sobrescrito)

        case .lixeira, .sobrescrever:
            let destino: URL
            let reservaDeSaida: Reservas.Reserva?
            do {
                if nomeDesejado == origem.lastPathComponent {
                    (destino, reservaDeSaida) = (origem, nil)
                } else {
                    (destino, reservaDeSaida) = try Reservas.destino(em: pasta, nome: nomeDesejado, ocupados: [])
                }
            } catch {
                descartar()
                throw .naoGravou
            }
            defer { if let reservaDeSaida { Reservas.liberar(reservaDeSaida) } }

            var registro = RegistroDaLixeira(origem: origem, versao: versao, temporario: temporario,
                                             destino: destino, assinatura: assinatura)
            let diario: Recuperacao.Diario
            do {
                diario = try Recuperacao.Diario(em: disco.pastaDoDiario)
                try diario.salvar(registro)
            } catch {
                descartar()
                throw .naoGravou
            }
            defer { withExtendedLifetime(diario) {} }
            guard VersaoDoArquivo(origem) == versao else {
                descartar()
                diario.concluir()
                throw .originalMudou
            }
            guard temporarioConfere() else {
                descartar()
                diario.concluir()
                throw .conferenciaFalhou
            }
            do {
                registro.lixeira = try disco.paraLixeira(origem)
                // Se outro arquivo chegou ao caminho depois da conferência, foi ele que saiu: volta.
                if let guardado = registro.lixeira, let saiu = VersaoDoArquivo(guardado), !saiu.mesmoArquivo(versao) {
                    do { try disco.mover(guardado, origem) } catch { throw ErroDoPrumo.originalForaDoLugar(guardado.path) }
                    descartar()
                    diario.concluir()
                    throw ErroDoPrumo.originalMudou
                }
            } catch let erro as ErroDoPrumo {
                throw erro
            } catch {
                if VersaoDoArquivo(origem) == versao {
                    descartar()
                    diario.concluir()
                    throw error is CancellationError ? .paradoNoMeio : .lixeiraFalhou
                }
                throw .trocaIncerta(origem.path, temporario.path)
            }
            let doTemporario = VersaoDoArquivo(temporario)
            do {
                try diario.salvar(registro)
                try disco.mover(temporario, destino)
            } catch {
                // Um volume de rede pode responder com erro depois de concluir a troca. Se o
                // temporário saiu e o destino tem exatamente os bytes conferidos, a saída existe.
                // O mesmo inode do temporário garante que é o arquivo desta tarefa, e não uma
                // cópia de bytes iguais feita por outro processo.
                if Recuperacao.ausente(temporario), let doTemporario,
                   VersaoDoArquivo(destino).map({ $0.volume == doTemporario.volume && $0.inode == doTemporario.inode }) == true,
                   registro.confere(destino) {
                    diario.concluir()
                    return Gravado(saida: destino, bytes: bytes, original: .naLixeira(registro.lixeira))
                }
                // Se a devolução falhar, o registro e o arquivo conferido ficam para a reabertura.
                guard let guardado = registro.lixeira else { throw .trocaIncerta(origem.path, temporario.path) }
                do { try disco.mover(guardado, origem) }
                catch { throw .originalForaDoLugar(guardado.path) }
                descartar()
                diario.concluir()
                throw .naoGravou
            }
            guard publicadoConfere(destino) else {
                // A saída mudou no instante da troca: ela volta para o temporário e o original sai
                // da Lixeira. Se algo falhar, o diário fica para a reabertura.
                guard let guardado = registro.lixeira, (try? disco.mover(destino, temporario)) != nil else {
                    throw .trocaIncerta(origem.path, destino.path)
                }
                do { try disco.mover(guardado, origem) }
                catch { throw .originalForaDoLugar(guardado.path) }
                descartar()
                diario.concluir()
                throw .conferenciaFalhou
            }
            diario.concluir()
            return Gravado(saida: destino, bytes: bytes, original: .naLixeira(registro.lixeira))
        }
    }

    /// Converte um vídeo pelo perfil de tela e cuida do original como na imagem. O ffmpeg grava
    /// direto no temporário; da conferência em diante, o caminho é o mesmo.
    public static func converterVideo(_ origem: URL, ficha: FichaDeVideo, ajustes: AjustesDeVideo,
                                      originais: Originais, pastaNova: URL?,
                                      progresso: (Double) -> Void = { _ in }) throws(ErroDoPrumo) -> Gravado {
        try converterVideo(origem, ficha: ficha, ajustes: ajustes, originais: originais, pastaNova: pastaNova,
                           disco: .real, progresso: progresso)
    }

    /// Os testes podem trocar a pasta entre a abertura e a criação do arquivo ou
    /// cancelar a tarefa logo antes da troca com o original.
    static func converterVideo(_ origem: URL, ficha: FichaDeVideo, ajustes: AjustesDeVideo,
                               originais: Originais, pastaNova: URL?, disco: Disco,
                               antesDeCriar: (URL) throws -> Void = { _ in },
                               antesDaTroca: () -> Void = {},
                               progresso: (Double) -> Void) throws(ErroDoPrumo) -> Gravado {
        // 0. Quem é o original agora. Se ele mudar até a troca, nada acontece com ele. Um Parar
        // que já chegou vale antes de qualquer outro erro.
        if Task.isCancelled { throw .paradoNoMeio }
        guard let versao = ficha.versao, versao.bytes == ficha.bytes else { throw .originalMudou }
        let reserva: Reservas.Reserva
        do {
            reserva = try Reservas.usar(origem, versao: versao, escrita: originais != .pastaNova)
        } catch {
            throw Task.isCancelled ? .paradoNoMeio : error
        }
        defer { Reservas.liberar(reserva) }
        let motivos = RaioX.avaliar(ficha, ajustes, extensao: origem.pathExtension).motivos
        let soRecipiente = ComandoDeVideo.soRecipiente(motivos)

        let pasta: URL
        switch originais {
        case .pastaNova:
            guard let pastaNova else { throw Task.isCancelled ? .paradoNoMeio : .naoGravou }
            pasta = pastaNova
        case .lixeira, .sobrescrever:
            pasta = origem.deletingLastPathComponent()
        }
        let nomeDesejado = NomesDeSaida.nome(original: origem.lastPathComponent, extensao: AjustesDeVideo.extensao)

        // 1 e 2. O ffmpeg recebe o arquivo já aberto, mesmo se a pasta mudar de nome.
        let trabalho: Temporario
        do {
            trabalho = try Temporario(em: pasta, extensao: AjustesDeVideo.extensao, antesDeCriar: antesDeCriar)
        } catch {
            throw Task.isCancelled ? .paradoNoMeio : error
        }
        let temporario = trabalho.url
        func descartar() { trabalho.descartar() }
        // Qualquer saída antes da troca descarta o temporário. O erro diz o que aconteceu primeiro:
        // o Parar, depois o original mudado (uma edição no meio pode quebrar a leitura do ffmpeg
        // ou encurtar a saída), e só então a falha que apareceu.
        func desistir(_ erro: ErroDoPrumo) -> ErroDoPrumo {
            descartar()
            if Task.isCancelled { return .paradoNoMeio }
            if VersaoDoArquivo(origem) != versao { return .originalMudou }
            return erro
        }
        do {
            try Video.codificar(origem, para: trabalho, ficha: ficha, ajustes: ajustes, motivos: motivos,
                                progresso: progresso)
        } catch {
            throw desistir(error)
        }

        // 3. Conferência. O caminho tem de levar ao arquivo que o ffmpeg gravou.
        // As datas vão antes para que a versão anotada seja a que chega ao passo 4.
        // A versão tem de permanecer a mesma entre a conferência e o cálculo da assinatura.
        // Parar durante a conferência encerra o ffmpeg dela e preserva o original.
        guard trabalho.noLugar else { throw desistir(.conferenciaFalhou) }
        copiarDatas(de: origem, para: temporario)
        guard let lida = VersaoDoArquivo(temporario),
              Video.conferir(temporario, original: ficha, ajustes: ajustes, soRecipiente: soRecipiente),
              let assinatura = Recuperacao.assinatura(temporario),
              trabalho.noLugar, VersaoDoArquivo(temporario) == lida else {
            throw desistir(.conferenciaFalhou)
        }

        // O ponto sem volta é a troca com o original. Um Parar que chega antes dela ganha: a saída
        // conferida é descartada e o original fica. `publicar` confere de novo logo antes de mexer
        // no original, e a troca no lugar e a Lixeira conferem mais uma vez por dentro.
        antesDaTroca()
        if Task.isCancelled { throw desistir(.paradoNoMeio) }

        // 4. O original.
        do {
            return try Parada.$valeAntesDaTroca.withValue(true) {
                try publicar(trabalho, conferido: lida, origem: origem, versao: versao, originais: originais,
                             pasta: pasta, nome: nomeDesejado, bytes: lida.bytes, assinatura: assinatura,
                             disco: disco)
            }
        } catch let erro as ErroDoPrumo {
            throw erro
        } catch {
            throw .naoGravou
        }
    }

    public static func copiarIntacto(_ origem: URL, para pasta: URL) throws(ErroDoPrumo) -> URL {
        try entregarIntacto(origem, ficha: Imagem.ficha(de: origem), para: pasta).saida
    }

    static func entregarIntacto(_ origem: URL, ficha: FichaDeImagem, para pasta: URL?) throws(ErroDoPrumo) -> Gravado {
        let reserva = try Reservas.usar(origem, ficha: ficha, escrita: false)
        defer { Reservas.liberar(reserva) }
        guard let pasta else {
            guard try Imagem.ficha(de: origem) == ficha else { throw .originalMudou }
            return Gravado(saida: origem, bytes: ficha.bytes, original: .intacto)
        }
        let trabalho = try Temporario(em: pasta, extensao: origem.pathExtension)
        let temp = trabalho.url
        defer { trabalho.descartar() }
        try trabalho.copiar(de: origem)
        guard VersaoDoArquivo(origem) == ficha.versao else { throw .originalMudou }
        var copiada = try Imagem.ficha(de: temp)
        copiada.versao = ficha.versao
        guard copiada == ficha, let assinatura = Recuperacao.assinatura(temp) else { throw .conferenciaFalhou }
        do {
            let saida = try moverParaNomeLivre(temp, pasta: pasta, nome: origem.lastPathComponent,
                                               conferir: { Recuperacao.assinatura($0) == assinatura })
            return Gravado(saida: saida, bytes: ficha.bytes, original: .intacto)
        } catch let erro as ErroDoPrumo {
            throw erro
        } catch { throw .naoGravou }
    }

    /// O mesmo para um vídeo que já está no prumo: a cópia confere byte a byte com o original.
    static func entregarIntacto(_ origem: URL, video ficha: FichaDeVideo, para pasta: URL?) throws(ErroDoPrumo) -> Gravado {
        guard let versao = ficha.versao, versao.bytes == ficha.bytes else { throw .originalMudou }
        let reserva = try Reservas.usar(origem, versao: versao, escrita: false)
        defer { Reservas.liberar(reserva) }
        guard let pasta else {
            guard VersaoDoArquivo(origem) == versao else { throw .originalMudou }
            return Gravado(saida: origem, bytes: ficha.bytes, original: .intacto)
        }
        let trabalho = try Temporario(em: pasta, extensao: origem.pathExtension)
        let temp = trabalho.url
        defer { trabalho.descartar() }
        try trabalho.copiar(de: origem)
        guard VersaoDoArquivo(origem) == versao else { throw .originalMudou }
        guard VersaoDoArquivo(temp)?.bytes == versao.bytes, let assinatura = Recuperacao.assinatura(temp),
              Recuperacao.assinatura(origem) == assinatura else { throw .conferenciaFalhou }
        guard VersaoDoArquivo(origem) == versao else { throw .originalMudou }
        do {
            let saida = try moverParaNomeLivre(temp, pasta: pasta, nome: origem.lastPathComponent,
                                               conferir: { Recuperacao.assinatura($0) == assinatura })
            return Gravado(saida: saida, bytes: ficha.bytes, original: .intacto)
        } catch let erro as ErroDoPrumo {
            throw erro
        } catch { throw .naoGravou }
    }

    static func moverParaNomeLivre(_ arquivo: URL, pasta: URL, nome: String,
                                   mover: (URL, URL) throws -> Void = Disco.real.mover,
                                   conferir: ((URL) -> Bool)? = nil) throws -> URL {
        var ocupados: Set<String> = []
        let antes = VersaoDoArquivo(arquivo)
        for _ in 0..<50 {
            let (destino, reserva) = try Reservas.destino(em: pasta, nome: nome, ocupados: ocupados)
            defer { Reservas.liberar(reserva) }
            do {
                try mover(arquivo, destino)
                return destino
            } catch let erro as CocoaError where erro.code == .fileWriteFileExists {
                ocupados.insert(destino.lastPathComponent)
            } catch {
                // Erro depois da troca concluída (volume de rede): o arquivo já está no destino.
                if let conferir, let antes, Recuperacao.ausente(arquivo),
                   VersaoDoArquivo(destino).map({ $0.volume == antes.volume && $0.inode == antes.inode }) == true {
                    if conferir(destino) { return destino }
                    // Publicou, mas os bytes já não são os conferidos: nada é apagado, e o erro
                    // diz onde a saída ficou.
                    throw ErroDoPrumo.saidaNaoConfere(destino.path)
                }
                throw error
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

/// Parar antes da troca com o original. Só o vídeo liga isso: a imagem termina a troca que
/// começou, como sempre fez, e um vídeo pode passar minutos entre a fila e a troca.
enum Parada {
    @TaskLocal static var valeAntesDaTroca = false
    static var pedida: Bool { valeAntesDaTroca && Task.isCancelled }
}

/// A pasta e o arquivo ficam abertos até o fim da gravação. Mesmo que o nome seja
/// reocupado, o descritor da escrita continua sendo do arquivo criado aqui.
final class Temporario {
    let url: URL
    let arquivo: FileHandle
    private let diretorio: Int32

    init(em pasta: URL, extensao: String, antesDeCriar: (URL) throws -> Void = { _ in }) throws(ErroDoPrumo) {
        let diretorio = open(pasta.path, O_RDONLY | O_DIRECTORY | O_CLOEXEC)
        guard diretorio >= 0 else { throw .naoGravou }
        self.diretorio = diretorio
        url = pasta.appendingPathComponent(NomesDeSaida.temporario(identificador: UUID().uuidString,
                                                                   extensao: extensao))
        do {
            try antesDeCriar(url)
            let fd = openat(diretorio, url.lastPathComponent, O_CREAT | O_EXCL | O_RDWR | O_CLOEXEC, 0o666)
            guard fd >= 0 else { throw ErroDoPrumo.naoGravou }
            arquivo = FileHandle(fileDescriptor: fd, closeOnDealloc: true)
        } catch {
            close(diretorio)
            throw .naoGravou
        }
    }

    /// Antes de ler pelo caminho, confere tanto a pasta quanto o arquivo.
    var noLugar: Bool {
        var aberta = stat(), atual = stat()
        return fstat(diretorio, &aberta) == 0 && stat(url.deletingLastPathComponent().path, &atual) == 0
            && aberta.st_dev == atual.st_dev && aberta.st_ino == atual.st_ino
            && Disco.mesmoArquivo(arquivo.fileDescriptor, url)
    }

    func copiar(de origem: URL) throws(ErroDoPrumo) {
        let entrada = open(origem.path, O_RDONLY | O_NOFOLLOW | O_CLOEXEC)
        guard entrada >= 0 else { throw .naoGravou }
        defer { close(entrada) }
        guard fcopyfile(entrada, arquivo.fileDescriptor, nil, copyfile_flags_t(COPYFILE_ALL)) == 0,
              noLugar else { throw .naoGravou }
    }

    /// A segunda passagem do +faststart lê com posição independente da escrita.
    /// Um dup compartilharia a posição. O openat acompanha a pasta renomeada.
    func abrirParaLeitura() throws(ErroDoPrumo) -> FileHandle {
        let fd = openat(diretorio, url.lastPathComponent, O_RDONLY | O_NOFOLLOW | O_NONBLOCK | O_CLOEXEC)
        guard fd >= 0 else { throw .naoGravou }
        var escrita = stat(), leitura = stat()
        guard fstat(arquivo.fileDescriptor, &escrita) == 0, fstat(fd, &leitura) == 0,
              escrita.st_dev == leitura.st_dev, escrita.st_ino == leitura.st_ino else {
            close(fd)
            throw .naoGravou
        }
        return FileHandle(fileDescriptor: fd, closeOnDealloc: true)
    }

    func descartar() {
        var criado = stat()
        guard fstat(arquivo.fileDescriptor, &criado) == 0 else { return }
        remover(volume: criado.st_dev, inode: criado.st_ino)
    }

    /// Só depois da permuta confirmada, o nome temporário guarda o original conferido.
    fileprivate func descartarOriginalPermutado(_ original: VersaoDoArquivo) {
        remover(volume: original.volume, inode: original.inode)
    }

    /// Nunca procura o nome na pasta substituta. Se a entrada mudou ou não puder
    /// ser identificada, fica onde está. A consulta e o unlinkat são chamadas separadas.
    private func remover(volume: dev_t, inode: ino_t) {
        url.lastPathComponent.withCString { nome in
            var atual = stat()
            guard fstatat(diretorio, nome, &atual, AT_SYMLINK_NOFOLLOW) == 0,
                  atual.st_dev == volume, atual.st_ino == inode else { return }
            _ = unlinkat(diretorio, nome, 0)
        }
    }

    deinit { close(diretorio) }
}

/// As operações de disco da troca com o original. Os testes trocam uma delas por uma que falha.
struct Disco: Sendable {
    var escrever: @Sendable (Data, FileHandle) throws -> Void
    var paraLixeira: @Sendable (URL) throws -> URL?
    var mover: @Sendable (URL, URL) throws -> Void
    var trocar: @Sendable (URL, URL) throws -> URL?

    var pastaDoDiario: URL = Recuperacao.pasta

    static let real = Disco(
        escrever: { dados, arquivo in try arquivo.write(contentsOf: dados) },
        paraLixeira: { url in try paraLixeiraEmSerie(url) },
        mover: { de, para in
            guard renamex_np(de.path, para.path, UInt32(RENAME_EXCL)) == 0 else {
                if errno == ENOTSUP {
                    try copiarComExclusividade(de, para: para)
                    return
                }
                if errno == EEXIST { throw CocoaError(.fileWriteFileExists) }
                throw POSIXError(POSIXErrorCode(rawValue: errno) ?? .EIO)
            }
        },
        trocar: { original, novo in
            // Preserve permissões e ACL ao publicar o inode novo, inclusive com Remover.
            guard copyfile(original.path, novo.path, nil, copyfile_flags_t(COPYFILE_STAT | COPYFILE_ACL)) == 0 else {
                throw POSIXError(POSIXErrorCode(rawValue: errno) ?? .EIO)
            }
            // Última chance de um Parar antes da troca, que é o ponto sem volta.
            if Parada.pedida { throw CancellationError() }
            // A permuta deixa o que estava no nome no lugar do temporário, para o converter conferir
            // que era o original lido antes de apagá-lo. Volumes sem permuta (exFAT) usam rename.
            if renamex_np(novo.path, original.path, UInt32(RENAME_SWAP)) == 0 { return original }
            guard errno == ENOTSUP || errno == EINVAL, rename(novo.path, original.path) == 0 else {
                throw POSIXError(POSIXErrorCode(rawValue: errno) ?? .EIO)
            }
            return original
        }
    )

    /// Volumes como exFAT recusam RENAME_EXCL. O descritor criado com O_EXCL pertence a esta
    /// publicação, e os bytes vão por ele: nada escrito aqui alcança um arquivo alheio, mesmo que
    /// o nome mude de dono no meio. Uma queda deixa no nome final o começo dos bytes conferidos,
    /// e a recuperação completa pelo mesmo caminho (Recuperacao.completar).
    static func copiarComExclusividade(_ de: URL, para destino: URL) throws {
        let entrada = open(de.path, O_RDONLY | O_NOFOLLOW)
        guard entrada >= 0 else { throw POSIXError(POSIXErrorCode(rawValue: errno) ?? .EIO) }
        defer { close(entrada) }
        let saida = open(destino.path, O_RDWR | O_CREAT | O_EXCL | O_NOFOLLOW, 0o600)
        guard saida >= 0 else {
            if errno == EEXIST { throw CocoaError(.fileWriteFileExists) }
            throw POSIXError(POSIXErrorCode(rawValue: errno) ?? .EIO)
        }
        defer { close(saida) }

        do {
            guard fcopyfile(entrada, saida, nil, copyfile_flags_t(COPYFILE_ALL)) == 0 else {
                throw POSIXError(POSIXErrorCode(rawValue: errno) ?? .EIO)
            }
            // No exFAT, o temporário nasce oculto porque o nome começa com ponto, e COPYFILE_ALL
            // leva essa marca junto. A saída tem de aparecer no Finder.
            mostrar(saida)
            guard fsync(saida) == 0 else { throw POSIXError(POSIXErrorCode(rawValue: errno) ?? .EIO) }
            guard mesmoArquivo(entrada, de), mesmoArquivo(saida, destino),
                  FileManager.default.contentsEqual(atPath: de.path, andPath: destino.path) else {
                throw CocoaError(.fileWriteUnknown)
            }
        } catch {
            // A remoção é por caminho, logo depois de conferir que o nome ainda é deste descritor.
            // Sobra uma janela curta entre as duas chamadas; o macOS não remove por descritor.
            if mesmoArquivo(saida, destino) { unlink(destino.path) }
            throw error
        }
        // A saída já está inteira e conferida. Se o temporário não sair, ele só sobra escondido.
        unlink(de.path)
    }

    /// Tira a marca de oculto que um nome com ponto deixa nos volumes FAT e exFAT.
    static func mostrar(_ fd: Int32) {
        var info = stat()
        guard fstat(fd, &info) == 0, info.st_flags & UInt32(UF_HIDDEN) != 0 else { return }
        fchflags(fd, info.st_flags & ~UInt32(UF_HIDDEN))
    }

    static func mostrar(_ url: URL) {
        let fd = open(url.path, O_RDONLY | O_NOFOLLOW)
        guard fd >= 0 else { return }
        mostrar(fd)
        close(fd)
    }

    static func mesmoArquivo(_ fd: Int32, _ url: URL) -> Bool {
        var aberto = stat(), atual = stat()
        return fstat(fd, &aberto) == 0 && lstat(url.path, &atual) == 0
            && aberto.st_dev == atual.st_dev && aberto.st_ino == atual.st_ino
    }

    /// Lixeira em série, com nova tentativa enquanto o arquivo continua no lugar. Num exFAT
    /// recém-montado, duas idas simultâneas falharam uma vez em 20 rodadas (revisão do PR 23).
    private static let filaDaLixeira = Mutex(())

    static func paraLixeiraEmSerie(_ url: URL,
                                   mandar: (URL) throws -> URL? = Disco.mandarParaLixeira) throws -> URL? {
        let antes = VersaoDoArquivo(url)
        return try filaDaLixeira.withLock { _ throws -> URL? in
            var tentativa = 1
            while true {
                // A espera na fila pode ser longa: um Parar que chega nela vence.
                if Parada.pedida { throw CancellationError() }
                do { return try mandar(url) } catch {
                    // Só tenta de novo se o mesmo arquivo continua no lugar. Outro que tenha chegado
                    // ao caminho depois do erro fica onde está.
                    guard tentativa < 3, antes != nil, VersaoDoArquivo(url)?.mesmoArquivo(antes) == true else { throw error }
                    tentativa += 1
                    usleep(100_000)
                }
            }
        }
    }

    static func mandarParaLixeira(_ url: URL) throws -> URL? {
        var resultado: NSURL?
        try FileManager.default.trashItem(at: url, resultingItemURL: &resultado)
        return resultado as URL?
    }
}
