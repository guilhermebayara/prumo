import Darwin
import Foundation
import Regras

/// O que entra na bancada: arquivos soltos e o conteúdo das pastas soltas.
public enum Entrada {
    /// Atributo estendido que marca a pasta nova criada pelo Prumo.
    static let marca = "br.gui.Prumo.saida"

    /// Marca a pasta como saída do Prumo. Se a marca não pegar (disco sem atributos estendidos),
    /// a pasta continua valendo; só a leitura seguinte não saberá pulá-la.
    static func marcar(_ pasta: URL) {
        let valor: [UInt8] = [1]
        _ = pasta.withUnsafeFileSystemRepresentation { caminho in
            guard let caminho else { return Int32(-1) }
            return setxattr(caminho, marca, valor, valor.count, 0, 0)
        }
    }

    /// Diz se a pasta foi criada pelo Prumo como saída de um lote.
    public static func ehSaidaDoPrumo(_ pasta: URL) -> Bool {
        pasta.withUnsafeFileSystemRepresentation { caminho in
            guard let caminho else { return false }
            return getxattr(caminho, marca, nil, 0, 0, 0) >= 0
        }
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
            let valores = try? url.resourceValues(forKeys: [.isDirectoryKey, .isPackageKey])
            guard valores?.isDirectory == true, valores?.isPackage != true else {
                resultado.append(url)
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
                if tipo?.isRegularFile == true,
                   !TipoDeArquivo.ehOcultoDoMac(item.lastPathComponent),
                   item.pathComponents.allSatisfy({ !$0.hasPrefix(".prumo-") }) {
                    resultado.append(item)
                }
            }
        }
        return resultado.sorted { $0.path.localizedStandardCompare($1.path) == .orderedAscending }
    }
}
