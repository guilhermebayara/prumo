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

extension VersaoDoArquivo {
    /// O mesmo arquivo com o mesmo conteúdo, sem olhar o ctime, que muda com rename e Lixeira.
    func mesmoArquivo(_ outra: VersaoDoArquivo?) -> Bool {
        guard let outra else { return false }
        return volume == outra.volume && inode == outra.inode && bytes == outra.bytes
            && segundos == outra.segundos && nanos == outra.nanos
    }
}

/// A mesma tabela atende a todas as filas. Só a consulta e a reserva usam o mutex.
/// A leitura, a codificação e as operações no volume continuam em paralelo.
enum Reservas {
    /// Um nome dentro de uma pasta, comparado como o volume compara. Num volume que não distingue
    /// caixa, "Σ.jpg" e "ς.jpg" são o mesmo nome; a chave dobra os dois para a mesma forma. A forma
    /// de normalização já não conta, porque a igualdade de String do Swift é canônica.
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
            nome = distingueCaixa ? url.lastPathComponent : NomesDeSaida.chave(url.lastPathComponent)
        }
    }

    /// O arquivo em si, qualquer que seja o nome pelo qual foi aberto.
    struct Arquivo: Hashable {
        let volume: Int32
        let inode: UInt64
    }

    struct Reserva: Hashable {
        let caminho: Caminho
        let arquivo: Arquivo?
    }

    private struct Tabela {
        // -1 indica escrita exclusiva. Uma contagem positiva indica leitores da mesma origem.
        var nomes: [Caminho: Int] = [:]
        var arquivos: [Arquivo: Int] = [:]
    }

    private static let tabela = Mutex(Tabela())

    static func usar(_ origem: URL, ficha: FichaDeImagem, escrita: Bool) throws(ErroDoPrumo) -> Reserva {
        guard let versao = ficha.versao, versao.bytes == ficha.bytes else { throw .originalMudou }
        return try usar(origem, versao: versao, escrita: escrita)
    }

    /// Reserva o original pelo nome e pela identidade. Dois nomes que o volume resolve para o
    /// mesmo arquivo caem na mesma reserva de identidade, mesmo que a chave de nome falhe.
    static func usar(_ origem: URL, versao: VersaoDoArquivo, escrita: Bool) throws(ErroDoPrumo) -> Reserva {
        let reserva = Reserva(caminho: try Caminho(origem), arquivo: Arquivo(volume: versao.volume, inode: versao.inode))
        let entrou = tabela.withLock { t in
            func cabe(_ atual: Int) -> Bool { atual == 0 || (!escrita && atual > 0) }
            let nome = t.nomes[reserva.caminho, default: 0]
            let arquivo = t.arquivos[reserva.arquivo!, default: 0]
            guard cabe(nome), cabe(arquivo) else { return false }
            t.nomes[reserva.caminho] = escrita ? -1 : nome + 1
            t.arquivos[reserva.arquivo!] = escrita ? -1 : arquivo + 1
            return true
        }
        guard entrou else { throw .originalMudou }
        guard VersaoDoArquivo(origem) == versao else {
            liberar(reserva)
            throw .originalMudou
        }
        return reserva
    }

    static func liberar(_ reserva: Reserva) {
        tabela.withLock { t in
            func soltar<K: Hashable>(_ chave: K, _ mapa: inout [K: Int]) {
                if let n = mapa[chave], n > 1 { mapa[chave] = n - 1 } else { mapa.removeValue(forKey: chave) }
            }
            soltar(reserva.caminho, &t.nomes)
            if let arquivo = reserva.arquivo { soltar(arquivo, &t.arquivos) }
        }
    }

    static func destino(em pasta: URL, nome: String, ocupados: Set<String>) throws -> (URL, Reserva) {
        // A listagem e as reservas formam uma única escolha entre as filas do app.
        // RENAME_EXCL, ou O_EXCL nos volumes que o recusam, decide a disputa com outros processos.
        let base = try Caminho(pasta.appendingPathComponent(nome))
        return try tabela.withLock { t in
            let existentes = try FileManager.default.contentsOfDirectory(atPath: pasta.path)
            let reservados = t.nomes.keys.filter { $0.pasta == base.pasta && $0.volume == base.volume }.map(\.nome)
            // `livre` dobra a caixa sempre, então nenhuma chave reservada escapa da comparação.
            let livre = NomesDeSaida.livre(nome, existentes: ocupados.union(existentes).union(reservados))
            let url = pasta.appendingPathComponent(livre)
            let chave = try Caminho(url)
            guard t.nomes[chave] == nil else { throw CocoaError(.fileWriteFileExists) }
            t.nomes[chave] = -1
            return (url, Reserva(caminho: chave, arquivo: nil))
        }
    }
}
