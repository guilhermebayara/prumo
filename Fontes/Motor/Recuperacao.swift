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

    /// SHA-256 de um arquivo regular, sem seguir link. Lê em blocos: um vídeo pode ter gigas.
    static func assinatura(_ url: URL) -> Data? {
        let fd = open(url.path, O_RDONLY | O_NOFOLLOW)
        guard fd >= 0 else { return nil }
        defer { close(fd) }
        var info = stat()
        guard fstat(fd, &info) == 0, info.st_mode & S_IFMT == S_IFREG else { return nil }
        return assinatura(fd, ate: Int64(info.st_size))
    }

    private static let bloco = 4 << 20

    /// SHA-256 dos primeiros `tamanho` bytes do descritor, lidos por posição.
    private static func assinatura(_ fd: Int32, ate tamanho: Int64) -> Data? {
        var hash = SHA256()
        var buffer = [UInt8](repeating: 0, count: bloco)
        var posicao: Int64 = 0
        while posicao < tamanho {
            let pedir = Int(min(Int64(bloco), tamanho - posicao))
            let n = buffer.withUnsafeMutableBytes { pread(fd, $0.baseAddress, pedir, off_t(posicao)) }
            guard n == pedir else { return nil }
            buffer.withUnsafeBytes { hash.update(bufferPointer: UnsafeRawBufferPointer(rebasing: $0.prefix(n))) }
            posicao += Int64(n)
        }
        return Data(hash.finalize())
    }

    /// Termina uma cópia exclusiva interrompida. Só age quando o destino é um arquivo regular
    /// menor que o temporário e cujos bytes são exatamente o começo dele. Lê, escreve e confere
    /// pelo mesmo descritor, então nada alcança outro arquivo que tome o nome no meio. Anda em
    /// blocos, para caber um vídeo grande.
    static func completar(_ destino: URL, com temporario: URL, assinatura: Data) throws -> Bool {
        let entrada = open(temporario.path, O_RDONLY | O_NOFOLLOW)
        guard entrada >= 0 else { return false }
        defer { close(entrada) }
        var deEntrada = stat()
        guard fstat(entrada, &deEntrada) == 0, deEntrada.st_mode & S_IFMT == S_IFREG,
              Self.assinatura(entrada, ate: Int64(deEntrada.st_size)) == assinatura else { return false }
        let total = Int64(deEntrada.st_size)

        let fd = open(destino.path, O_RDWR | O_NOFOLLOW)
        guard fd >= 0 else { return false }
        defer { close(fd) }
        var info = stat()
        // Um arquivo vazio não diz de quem é: fica como pendência, para a pessoa decidir.
        guard fstat(fd, &info) == 0, info.st_mode & S_IFMT == S_IFREG, info.st_size > 0, Int64(info.st_size) < total,
              Disco.mesmoArquivo(fd, destino) else { return false }
        let tamanho = Int64(info.st_size)
        guard iguais(fd, entrada, ate: tamanho) else { return false }

        var buffer = [UInt8](repeating: 0, count: bloco)
        var posicao = tamanho
        while posicao < total {
            let pedir = Int(min(Int64(bloco), total - posicao))
            let lidos = buffer.withUnsafeMutableBytes { pread(entrada, $0.baseAddress, pedir, off_t(posicao)) }
            guard lidos == pedir else { throw POSIXError(POSIXErrorCode(rawValue: errno) ?? .EIO) }
            let escritos = buffer.withUnsafeBytes { pwrite(fd, $0.baseAddress, pedir, off_t(posicao)) }
            guard escritos == pedir else { throw POSIXError(POSIXErrorCode(rawValue: errno) ?? .EIO) }
            posicao += Int64(pedir)
        }
        Disco.mostrar(fd)
        guard fsync(fd) == 0 else { throw POSIXError(POSIXErrorCode(rawValue: errno) ?? .EIO) }
        guard Self.assinatura(fd, ate: total) == assinatura, Disco.mesmoArquivo(fd, destino) else {
            throw ErroDoPrumo.conferenciaFalhou
        }
        return true
    }

    /// Os primeiros `tamanho` bytes dos dois descritores são os mesmos.
    private static func iguais(_ a: Int32, _ b: Int32, ate tamanho: Int64) -> Bool {
        var x = [UInt8](repeating: 0, count: bloco), y = [UInt8](repeating: 0, count: bloco)
        var posicao: Int64 = 0
        while posicao < tamanho {
            let pedir = Int(min(Int64(bloco), tamanho - posicao))
            let na = x.withUnsafeMutableBytes { pread(a, $0.baseAddress, pedir, off_t(posicao)) }
            let nb = y.withUnsafeMutableBytes { pread(b, $0.baseAddress, pedir, off_t(posicao)) }
            guard na == pedir, nb == pedir, x.prefix(pedir) == y.prefix(pedir) else { return false }
            posicao += Int64(pedir)
        }
        return true
    }

    static func ausente(_ url: URL) -> Bool {
        var info = stat()
        return lstat(url.path, &info) == -1 && errno == ENOENT
    }
}
