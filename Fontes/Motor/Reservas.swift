import Darwin
import Foundation
import Regras
import Synchronization

extension VersaoDoArquivo {
    init?(_ url: URL) {
        var info = stat()
        guard lstat(url.path, &info) == 0, info.st_mode & S_IFMT == S_IFREG else { return nil }
        self.init(volume: info.st_dev, inode: info.st_ino, bytes: info.st_size,
                  segundos: info.st_mtimespec.tv_sec, nanos: info.st_mtimespec.tv_nsec,
                  alteracao: info.st_ctimespec.tv_sec, nanosAlteracao: info.st_ctimespec.tv_nsec)
    }
}

/// A mesma tabela atende a todas as filas. Só a consulta e a reserva usam o mutex.
/// A leitura, a codificação e as operações no volume continuam em paralelo.
enum Reservas {
    struct Caminho: Hashable {
        let volume: Int32
        let pasta: UInt64
        let nome: String

        init(_ url: URL) throws(ErroDoPrumo) {
            var info = stat()
            guard stat(url.deletingLastPathComponent().path, &info) == 0 else { throw .naoGravou }
            volume = info.st_dev
            pasta = info.st_ino
            let distingueCaixa = pathconf(url.deletingLastPathComponent().path, _PC_CASE_SENSITIVE) == 1
            nome = distingueCaixa ? url.lastPathComponent : url.lastPathComponent.lowercased()
        }
    }

    // -1 indica escrita exclusiva. Uma contagem positiva indica leitores da mesma origem.
    private static let usos = Mutex<[Caminho: Int]>([:])

    static func usar(_ origem: URL, ficha: FichaDeImagem, escrita: Bool) throws(ErroDoPrumo) -> Caminho {
        let chave = try Caminho(origem)
        let entrou = usos.withLock { usos in
            let atual = usos[chave, default: 0]
            guard atual == 0 || (!escrita && atual > 0) else { return false }
            usos[chave] = escrita ? -1 : atual + 1
            return true
        }
        guard entrou else { throw .originalMudou }
        guard let esperada = ficha.versao, esperada.bytes == ficha.bytes, VersaoDoArquivo(origem) == esperada else {
            liberar(chave)
            throw .originalMudou
        }
        return chave
    }

    static func liberar(_ chave: Caminho) {
        usos.withLock { usos in
            if let n = usos[chave], n > 1 { usos[chave] = n - 1 }
            else { usos.removeValue(forKey: chave) }
        }
    }

    static func destino(em pasta: URL, nome: String, ocupados: Set<String>) throws -> (URL, Caminho) {
        // A listagem e as reservas formam uma única escolha entre as filas do app.
        // RENAME_EXCL decide a disputa final com outros processos.
        let base = try Caminho(pasta.appendingPathComponent(nome))
        return try usos.withLock { usos in
            let existentes = try FileManager.default.contentsOfDirectory(atPath: pasta.path)
            let reservados = usos.keys.filter { $0.pasta == base.pasta && $0.volume == base.volume }.map(\.nome)
            let livre = NomesDeSaida.livre(nome, existentes: ocupados.union(existentes).union(reservados))
            let url = pasta.appendingPathComponent(livre)
            let chave = try Caminho(url)
            usos[chave] = -1
            return (url, chave)
        }
    }
}
