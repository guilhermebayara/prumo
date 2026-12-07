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
                Entrada.marcar(url)
                return url
            } catch let erro as CocoaError where erro.code == .fileWriteFileExists {
                continue
            } catch {
                throw .outro(error.localizedDescription)
            }
        }
        throw .naoGravou
    }

    /// Converte um arquivo e cuida do original conforme a escolha do lote.
    public static func converter(_ origem: URL, ficha: FichaDeImagem, ajustes: AjustesDeImagem,
                                 originais: Originais, pastaNova: URL?,
                                 gravaveis: Set<FormatoDeImagem> = Imagem.gravaveis) throws(ErroDoPrumo) -> Gravado {
        let fm = FileManager.default
        let formato = ajustes.formatoDeSaida(para: ficha.formato)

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

        // 2. Temporário escondido, na pasta da saída.
        let temporario = pasta.appendingPathComponent(
            NomesDeSaida.temporario(identificador: UUID().uuidString, extensao: formato.extensao))
        do {
            try dados.write(to: temporario, options: .withoutOverwriting)
        } catch {
            throw .naoGravou
        }
        func descartar() { try? fm.removeItem(at: temporario) }

        // 3. Conferência.
        let esperado = min(ficha.maiorLado, ajustes.ladoMaximo ?? ficha.maiorLado)
        guard Imagem.conferir(temporario, formato: formato, maiorLado: esperado) else {
            descartar()
            throw .conferenciaFalhou
        }
        copiarDatas(de: origem, para: temporario)
        let bytes = Int64(dados.count)

        // 4. O original.
        switch originais {
        case .pastaNova:
            do {
                let saida = try moverParaNomeLivre(temporario, pasta: pasta, nome: nomeDesejado)
                return Gravado(saida: saida, bytes: bytes, original: .intacto)
            } catch {
                descartar()
                throw .naoGravou
            }

        case .sobrescrever where NomesDeSaida.mesmoNome(nomeDesejado, origem.lastPathComponent):
            // Troca atômica no lugar: o original só some quando a saída já ocupa o nome.
            do {
                let saida = try fm.replaceItemAt(origem, withItemAt: temporario) ?? origem
                return Gravado(saida: saida, bytes: bytes, original: .sobrescrito)
            } catch {
                descartar()
                throw .naoGravou
            }

        case .lixeira, .sobrescrever:
            // Sobrescrever com troca de formato também manda o original para a Lixeira: nunca
            // apagamos sem volta um arquivo que a saída não substituiu no mesmo nome.
            var naLixeira: NSURL?
            do {
                try fm.trashItem(at: origem, resultingItemURL: &naLixeira)
            } catch {
                descartar()
                throw .lixeiraFalhou
            }
            do {
                let saida = try moverParaNomeLivre(temporario, pasta: pasta, nome: nomeDesejado)
                return Gravado(saida: saida, bytes: bytes, original: .naLixeira(naLixeira as URL?))
            } catch {
                // Devolve o original da Lixeira e descarta a saída.
                if let volta = naLixeira as URL? { try? fm.moveItem(at: volta, to: origem) }
                descartar()
                throw .naoGravou
            }
        }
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
    static func moverParaNomeLivre(_ arquivo: URL, pasta: URL, nome: String) throws -> URL {
        let fm = FileManager.default
        for _ in 0..<50 {
            let existentes = Set((try? fm.contentsOfDirectory(atPath: pasta.path)) ?? [])
            let destino = pasta.appendingPathComponent(NomesDeSaida.livre(nome, existentes: existentes))
            do {
                try fm.moveItem(at: arquivo, to: destino)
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
