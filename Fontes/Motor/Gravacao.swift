import CryptoKit
import Darwin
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

        // 2. Temporário escondido, na pasta da saída. O nome leva um UUID novo, então o que
        // existir nesse caminho depois de uma falha só pode ser pedaço desta gravação.
        let trabalho = try Temporario(em: pasta, extensao: formato.extensao)
        let temporario = trabalho.url
        func descartar() { trabalho.descartar() }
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

        // 4. O original. Antes de mexer nele, confere de novo que é o mesmo arquivo lido.
        if VersaoDoArquivo(origem) != versao {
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
                    throw .naoGravou
                }
                // Sem confirmação do volume, preserve as duas localizações para inspeção.
                throw .trocaIncerta(origem.path, temporario.path)
            }

        case .lixeira, .sobrescrever:
            let destino: URL
            let reservaDeSaida: Reservas.Caminho?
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
                                             destino: destino, assinatura: Data(SHA256.hash(data: dados)))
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
            do {
                registro.lixeira = try disco.paraLixeira(origem)
            } catch {
                if VersaoDoArquivo(origem) == versao {
                    descartar()
                    diario.concluir()
                    throw .lixeiraFalhou
                }
                throw .trocaIncerta(origem.path, temporario.path)
            }
            do {
                try diario.salvar(registro)
                try disco.mover(temporario, destino)
                diario.concluir()
                return Gravado(saida: destino, bytes: bytes, original: .naLixeira(registro.lixeira))
            } catch {
                // Se a devolução falhar, o registro e o JPEG conferido ficam para a reabertura.
                guard let guardado = registro.lixeira else { throw .trocaIncerta(origem.path, temporario.path) }
                do { try disco.mover(guardado, origem) }
                catch { throw .originalForaDoLugar(guardado.path) }
                descartar()
                diario.concluir()
                throw .naoGravou
            }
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
        do { try FileManager.default.copyItem(at: origem, to: temp) }
        catch { throw .naoGravou }
        guard VersaoDoArquivo(origem) == ficha.versao else { throw .originalMudou }
        var copiada = try Imagem.ficha(de: temp)
        copiada.versao = ficha.versao
        guard copiada == ficha else { throw .conferenciaFalhou }
        do {
            let saida = try moverParaNomeLivre(temp, pasta: pasta, nome: origem.lastPathComponent)
            return Gravado(saida: saida, bytes: ficha.bytes, original: .intacto)
        } catch { throw .naoGravou }
    }

    static func moverParaNomeLivre(_ arquivo: URL, pasta: URL, nome: String,
                                   mover: (URL, URL) throws -> Void = Disco.real.mover) throws -> URL {
        var ocupados: Set<String> = []
        for _ in 0..<50 {
            let (destino, reserva) = try Reservas.destino(em: pasta, nome: nome, ocupados: ocupados)
            defer { Reservas.liberar(reserva) }
            do {
                try mover(arquivo, destino)
                return destino
            } catch let erro as CocoaError where erro.code == .fileWriteFileExists {
                ocupados.insert(destino.lastPathComponent)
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

/// O descritor continua apontando para a pasta se ela for renomeada durante a escrita.
private final class Temporario {
    let url: URL
    private let diretorio: Int32

    init(em pasta: URL, extensao: String) throws(ErroDoPrumo) {
        diretorio = open(pasta.path, O_RDONLY | O_DIRECTORY)
        guard diretorio >= 0 else { throw .naoGravou }
        url = pasta.appendingPathComponent(NomesDeSaida.temporario(identificador: UUID().uuidString,
                                                                   extensao: extensao))
    }

    func descartar() { _ = unlinkat(diretorio, url.lastPathComponent, 0) }
    deinit { close(diretorio) }
}

/// As operações de disco da troca com o original. Os testes trocam uma delas por uma que falha.
struct Disco: Sendable {
    var escrever: @Sendable (Data, URL) throws -> Void
    var paraLixeira: @Sendable (URL) throws -> URL?
    var mover: @Sendable (URL, URL) throws -> Void
    var trocar: @Sendable (URL, URL) throws -> URL?

    var pastaDoDiario: URL = Recuperacao.pasta

    static let real = Disco(
        escrever: { dados, url in try dados.write(to: url, options: .withoutOverwriting) },
        paraLixeira: { url in
            var resultado: NSURL?
            try FileManager.default.trashItem(at: url, resultingItemURL: &resultado)
            return resultado as URL?
        },
        mover: { de, para in
            guard renamex_np(de.path, para.path, UInt32(RENAME_EXCL)) == 0 else {
                if errno == ENOTSUP {
                    try publicarComMarca(de, para: para)
                    return
                }
                if errno == EEXIST { throw CocoaError(.fileWriteFileExists) }
                throw POSIXError(POSIXErrorCode(rawValue: errno) ?? .EIO)
            }
        },
        trocar: { original, novo in
            // Preserve permissões e ACL ao publicar o inode novo, inclusive com Remover.
            guard copyfile(original.path, novo.path, nil, copyfile_flags_t(COPYFILE_STAT | COPYFILE_ACL)) == 0,
                  rename(novo.path, original.path) == 0 else {
                throw POSIXError(POSIXErrorCode(rawValue: errno) ?? .EIO)
            }
            return original
        }
    )

    /// Volumes como exFAT recusam RENAME_EXCL. O nome final é tomado com O_EXCL por uma marca
    /// pequena que leva o nome do temporário; depois rename troca a marca pelo arquivo inteiro.
    /// Assim o nome final nunca mostra bytes parciais: guarda a marca desta publicação ou a saída
    /// completa. Se o processo cair entre os dois passos, a recuperação reconhece a marca.
    static func publicarComMarca(_ de: URL, para destino: URL) throws {
        let conteudo = marca(de)
        let fd = open(destino.path, O_WRONLY | O_CREAT | O_EXCL | O_NOFOLLOW, 0o600)
        guard fd >= 0 else {
            if errno == EEXIST { throw CocoaError(.fileWriteFileExists) }
            throw POSIXError(POSIXErrorCode(rawValue: errno) ?? .EIO)
        }
        let gravou = conteudo.withUnsafeBytes { Darwin.write(fd, $0.baseAddress, $0.count) } == conteudo.count
            && fsync(fd) == 0
        guard gravou else {
            // O descritor ainda aponta para o que esta chamada criou; só isso sai do caminho.
            var aberto = stat(), atual = stat()
            if fstat(fd, &aberto) == 0, lstat(destino.path, &atual) == 0,
               aberto.st_dev == atual.st_dev, aberto.st_ino == atual.st_ino {
                unlink(destino.path)
            }
            close(fd)
            throw CocoaError(.fileWriteUnknown)
        }
        close(fd)
        do {
            try trocarMarca(de, destino)
        } catch {
            // A marca não pode ficar como se fosse uma saída. Se a troca chegou a acontecer,
            // a marca já não está lá e o arquivo publicado fica.
            if temMarca(destino, de: de) { unlink(destino.path) }
            throw error
        }
    }

    /// Troca a marca desta publicação pelo arquivo. Qualquer outro conteúdo no destino fica.
    static func trocarMarca(_ de: URL, _ destino: URL) throws {
        guard temMarca(destino, de: de) else { throw CocoaError(.fileWriteFileExists) }
        guard rename(de.path, destino.path) == 0 else {
            throw POSIXError(POSIXErrorCode(rawValue: errno) ?? .EIO)
        }
    }

    static func temMarca(_ destino: URL, de: URL) -> Bool {
        let esperada = marca(de)
        var info = stat()
        guard lstat(destino.path, &info) == 0, info.st_mode & S_IFMT == S_IFREG,
              info.st_size == off_t(esperada.count),
              let lido = try? Data(contentsOf: destino, options: .uncached) else { return false }
        return lido == esperada
    }

    private static func marca(_ de: URL) -> Data {
        Data("prumo-reserva \(de.lastPathComponent)\n".utf8)
    }
}
