import CryptoKit
import Darwin
import Foundation
import Regras

/// O registro precede a Lixeira. Mesmo que o processo morra dentro de trashItem, já se
/// conhece o nome público e a assinatura dos bytes conferidos no temporário.
struct RegistroDaLixeira: Codable {
    let origem: URL
    let versao: VersaoDoArquivo
    let temporario: URL
    let destino: URL
    let assinatura: Data
    var lixeira: URL?

    func confere(_ url: URL) -> Bool {
        guard VersaoDoArquivo(url) != nil, let dados = try? Data(contentsOf: url, options: .uncached) else { return false }
        return Data(SHA256.hash(data: dados)) == assinatura
    }
}

public enum Recuperacao {
    static var pasta: URL {
        URL.applicationSupportDirectory
            .appending(path: Bundle.main.bundleIdentifier ?? "br.gui.Prumo.motor", directoryHint: .isDirectory)
            .appending(path: "Transacoes", directoryHint: .isDirectory)
    }

    // O registro pode ser regravado por rename atômico. O bloqueio fica no diretório estável
    // para que uma segunda instância não reconcilie operações ainda ativas da primeira.
    final class Diario {
        let arquivo: URL
        private let diretorio: Int32

        init(em pasta: URL) throws {
            try FileManager.default.createDirectory(at: pasta, withIntermediateDirectories: true)
            arquivo = pasta.appendingPathComponent(UUID().uuidString + ".json")
            diretorio = try Recuperacao.bloquear(pasta, LOCK_SH)
        }

        deinit { close(diretorio) }

        func salvar(_ registro: RegistroDaLixeira) throws {
            try JSONEncoder().encode(registro).write(to: arquivo, options: .atomic)
        }

        func concluir() { try? FileManager.default.removeItem(at: arquivo) }
    }

    private static func bloquear(_ pasta: URL, _ modo: Int32) throws -> Int32 {
        let fd = open(pasta.path, O_RDONLY | O_DIRECTORY)
        guard fd >= 0 else { throw POSIXError(POSIXErrorCode(rawValue: errno) ?? .EIO) }
        guard flock(fd, modo) == 0 else {
            let erro = POSIXErrorCode(rawValue: errno) ?? .EIO
            close(fd)
            throw POSIXError(erro)
        }
        return fd
    }

    public static func reconciliar(_ idioma: Idioma) -> [String] { reconciliar(em: pasta, idioma: idioma) }

    static func reconciliar(em pasta: URL, idioma: Idioma) -> [String] {
        let fm = FileManager.default
        do {
            let fd = try bloquear(pasta, LOCK_EX | LOCK_NB)
            defer { close(fd) }
            let arquivos = try fm.contentsOfDirectory(at: pasta, includingPropertiesForKeys: nil)
            return arquivos.filter { $0.pathExtension == "json" }.map { recuperar(arquivo: $0, idioma: idioma) }
        } catch let erro as POSIXError where erro.code == .EWOULDBLOCK || erro.code == .ENOENT {
            return []
        } catch {
            return [idioma.texto("Não consegui ler o registro em ", "Couldn't read the recovery log at ") + pasta.path]
        }
    }

    private static func recuperar(arquivo: URL, idioma: Idioma) -> String {
        let registro: RegistroDaLixeira
        do {
            registro = try JSONDecoder().decode(RegistroDaLixeira.self, from: Data(contentsOf: arquivo))
        } catch {
            return idioma.texto("Não consegui ler o registro em ", "Couldn't read the recovery log at ") + arquivo.path
        }
        do {
            let caminho = try reconciliar(registro)
            try FileManager.default.removeItem(at: arquivo)
            return idioma.texto("Arquivo preservado em ", "File preserved at ") + caminho.path
        } catch {
            let caminhos = [registro.origem, registro.destino, registro.temporario, registro.lixeira, arquivo]
                .compactMap { $0?.path }
            return idioma.texto("Recuperação pendente", "Recovery pending") + "\n" + caminhos.joined(separator: "\n")
        }
    }

    private static func reconciliar(_ r: RegistroDaLixeira) throws -> URL {
        if ausente(r.temporario) {
            if r.confere(r.destino) { return r.destino }
            if VersaoDoArquivo(r.origem) == r.versao { return r.origem }
            throw ErroDoPrumo.conferenciaFalhou
        }
        guard r.confere(r.temporario) else { throw ErroDoPrumo.conferenciaFalhou }
        if VersaoDoArquivo(r.origem) == r.versao {
            try FileManager.default.removeItem(at: r.temporario)
            return r.origem
        }
        // Registros gravados antes da marca: a cópia exclusiva pode ter terminado os bytes antes
        // de remover o temporário.
        if r.confere(r.destino) {
            try FileManager.default.removeItem(at: r.temporario)
            return r.destino
        }
        guard ausente(r.origem) else { throw ErroDoPrumo.originalMudou }
        // Em volumes sem RENAME_EXCL, a queda pode ter deixado só a marca desta publicação no
        // nome final. Ela é trocada pelo temporário conferido; outro conteúdo fica como está.
        if Disco.temMarca(r.destino, de: r.temporario) {
            try Disco.trocarMarca(r.temporario, r.destino)
            return r.destino
        }
        try Disco.real.mover(r.temporario, r.destino)
        return r.destino
    }

    static func ausente(_ url: URL) -> Bool {
        var info = stat()
        return lstat(url.path, &info) == -1 && errno == ENOENT
    }
}
