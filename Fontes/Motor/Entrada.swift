import Darwin
import Foundation
import Regras

/// O que entra na bancada: arquivos soltos e o conteúdo das pastas soltas.
public enum Entrada {
    /// Atributo estendido que marca a pasta nova criada pelo Prumo.
    static let marca = "br.gui.Prumo.saida"

    /// Arquivo escondido que marca a pasta quando o disco não guarda atributos estendidos.
    static let arquivoDaMarca = ".prumo-saida"

    /// Marca a pasta como saída do Prumo: no atributo estendido e, se ele não pegar, num arquivo
    /// escondido dentro dela. Falha só se as duas marcas falharem.
    static func marcar(_ pasta: URL) throws {
        let valor: [UInt8] = [1]
        let resultado = pasta.withUnsafeFileSystemRepresentation { caminho -> Int32 in
            guard let caminho else { return -1 }
            return setxattr(caminho, marca, valor, valor.count, 0, 0)
        }
        if resultado == 0 { return }
        try Data([1]).write(to: pasta.appendingPathComponent(arquivoDaMarca), options: .withoutOverwriting)
    }

    /// Diz se a pasta foi criada pelo Prumo como saída de um lote.
    public static func ehSaidaDoPrumo(_ pasta: URL) -> Bool {
        let temAtributo = pasta.withUnsafeFileSystemRepresentation { caminho in
            guard let caminho else { return false }
            return getxattr(caminho, marca, nil, 0, 0, 0) >= 0
        }
        return temAtributo || FileManager.default.fileExists(atPath: pasta.appendingPathComponent(arquivoDaMarca).path)
    }

    static func arquivoRegular(_ url: URL) -> Bool {
        let atual = URL(fileURLWithPath: url.path)
        let tipo = try? atual.resourceValues(forKeys: [.isRegularFileKey, .isAliasFileKey, .isSymbolicLinkKey])
        return tipo?.isRegularFile == true && tipo?.isAliasFile == false && tipo?.isSymbolicLink == false
    }

    /// Abre as pastas soltas e devolve os arquivos, em ordem de nome.
    /// Dentro de uma pasta solta, as pastas de saída do Prumo ficam de fora, para que soltar a
    /// mesma pasta de novo não traga as saídas do lote anterior. Uma pasta de saída solta
    /// diretamente continua valendo: aí a pessoa pediu por ela.
    public static func expandir(_ urls: [URL]) -> [URL] {
        var resultado: [URL] = []
        let fm = FileManager.default
        for url in urls {
            guard !TipoDeArquivo.ehOcultoDoMac(url.lastPathComponent) else { continue }
            let valores = try? url.resourceValues(forKeys: [.isDirectoryKey, .isPackageKey, .isSymbolicLinkKey, .isAliasFileKey])
            guard valores?.isSymbolicLink == false, valores?.isAliasFile == false else { continue }
            guard valores?.isDirectory == true, valores?.isPackage != true else {
                if arquivoRegular(url) { resultado.append(url) }
                continue
            }
            let enumerador = fm.enumerator(at: url, includingPropertiesForKeys: [.isRegularFileKey, .isDirectoryKey],
                                           options: [.skipsHiddenFiles, .skipsPackageDescendants])
            while let item = enumerador?.nextObject() as? URL {
                let tipo = try? item.resourceValues(forKeys: [.isRegularFileKey, .isDirectoryKey])
                if tipo?.isDirectory == true {
                    if ehSaidaDoPrumo(item) { enumerador?.skipDescendants() }
                    continue
                }
                if tipo?.isRegularFile == true, arquivoRegular(item),
                   !TipoDeArquivo.ehOcultoDoMac(item.lastPathComponent),
                   item.pathComponents.allSatisfy({ !$0.hasPrefix(".prumo-") }) {
                    resultado.append(item)
                }
            }
        }
        // O mesmo arquivo solto duas vezes (sozinho e dentro da pasta) entra uma vez só.
        var vistos: Set<String> = []
        let unicos = resultado.filter { vistos.insert($0.standardizedFileURL.resolvingSymlinksInPath().path).inserted }
        return unicos.sorted { $0.path.localizedStandardCompare($1.path) == .orderedAscending }
    }
}
