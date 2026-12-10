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
        Recuperacao.assinatura(url) == assinatura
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
            if r.confere(r.destino) { Disco.mostrar(r.destino); return r.destino }
            if VersaoDoArquivo(r.origem) == r.versao { return r.origem }
            throw ErroDoPrumo.conferenciaFalhou
        }
        guard r.confere(r.temporario) else { throw ErroDoPrumo.conferenciaFalhou }
        if VersaoDoArquivo(r.origem) == r.versao {
            try FileManager.default.removeItem(at: r.temporario)
            return r.origem
        }
        // A cópia exclusiva pode ter terminado os bytes antes de remover o temporário.
        if r.confere(r.destino) {
            // Uma queda depois do último byte e antes de tirar o oculto deixaria a saída escondida.
            Disco.mostrar(r.destino)
            try FileManager.default.removeItem(at: r.temporario)
            return r.destino
        }
        // Queda no meio da cópia exclusiva: o nome final guarda o começo dos bytes conferidos. Vem
        // antes da checagem da origem porque, quando a saída mantém o nome, origem e destino são a
        // mesma entrada. Só depois de o original ter ido para a Lixeira a cópia pode ter começado.
        if r.lixeira != nil, try completar(r.destino, com: r.temporario, assinatura: r.assinatura) {
            try FileManager.default.removeItem(at: r.temporario)
            return r.destino
        }
        guard ausente(r.origem) else { throw ErroDoPrumo.originalMudou }
        try Disco.real.mover(r.temporario, r.destino)
        return r.destino
    }

    /// SHA-256 de um arquivo regular, sem seguir link.
    static func assinatura(_ url: URL) -> Data? {
        guard VersaoDoArquivo(url) != nil, let dados = try? Data(contentsOf: url, options: .uncached) else { return nil }
        return Data(SHA256.hash(data: dados))
    }

    /// Termina uma cópia exclusiva interrompida. Só age quando o destino é um arquivo regular
    /// menor que o temporário e cujos bytes são exatamente o começo dele. Lê, escreve e confere
    /// pelo mesmo descritor, então nada alcança outro arquivo que tome o nome no meio.
    static func completar(_ destino: URL, com temporario: URL, assinatura: Data) throws -> Bool {
        let dados = try Data(contentsOf: temporario, options: .uncached)
        guard Data(SHA256.hash(data: dados)) == assinatura else { return false }
        let fd = open(destino.path, O_RDWR | O_NOFOLLOW)
        guard fd >= 0 else { return false }
        defer { close(fd) }
        var info = stat()
        // Um arquivo vazio não diz de quem é: fica como pendência, para a pessoa decidir.
        guard fstat(fd, &info) == 0, info.st_mode & S_IFMT == S_IFREG, info.st_size > 0,
              info.st_size < off_t(dados.count),
              Disco.mesmoArquivo(fd, destino) else { return false }
        let tamanho = Int(info.st_size)
        guard ler(fd, tamanho) == dados.prefix(tamanho) else { return false }

        let resto = dados.dropFirst(tamanho)
        let escritos = resto.withUnsafeBytes { pwrite(fd, $0.baseAddress, $0.count, off_t(tamanho)) }
        Disco.mostrar(fd)
        guard escritos == resto.count, fsync(fd) == 0 else {
            throw POSIXError(POSIXErrorCode(rawValue: errno) ?? .EIO)
        }
        guard ler(fd, dados.count) == dados, Disco.mesmoArquivo(fd, destino) else {
            throw ErroDoPrumo.conferenciaFalhou
        }
        return true
    }

    private static func ler(_ fd: Int32, _ tamanho: Int) -> Data? {
        guard tamanho > 0 else { return Data() }
        var lido = Data(count: tamanho)
        let n = lido.withUnsafeMutableBytes { pread(fd, $0.baseAddress, tamanho, 0) }
        return n == tamanho ? lido : nil
    }

    static func ausente(_ url: URL) -> Bool {
        var info = stat()
        return lstat(url.path, &info) == -1 && errno == ENOENT
    }
}
