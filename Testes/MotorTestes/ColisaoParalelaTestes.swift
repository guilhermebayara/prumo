import CoreGraphics
import Foundation
import ImageIO
@testable import Motor
import Regras
import Testing
import UniformTypeIdentifiers

@Suite("Colisão de nomes em paralelo", .serialized)
struct ColisaoParalelaTestes {
    @Test("Oito conversões pela fila preservam todas as saídas em Prontos")
    func filaPastaNova() async throws {
        let bancada = try Bancada()
        let lote = try bancada.loteDeOito()
        let pasta = try Gravacao.criarPastaNova(em: bancada.pasta, idioma: .portugues)

        let gravados = await rodarFila(lote, originais: .pastaNova, pasta: pasta, bancada: bancada)
        try conferirSaidas(gravados, do: lote, em: pasta)
        for tarefa in lote {
            #expect(gravados[tarefa.id]?.original == .intacto)
        }
    }

    @Test("Oito conversões pela fila preservam as saídas e os originais na Lixeira")
    func filaLixeira() async throws {
        let bancada = try Bancada()
        let lote = try bancada.loteDeOito()
        let originais = try lote.map { try Data(contentsOf: $0.origem) }

        let gravados = await rodarFila(lote, originais: .lixeira, pasta: nil, bancada: bancada)
        var itensNaLixeira: Set<URL> = []
        for (tarefa, bytes) in zip(lote, originais) {
            guard case .naLixeira(let url)? = gravados[tarefa.id]?.original, let url else {
                Issue.record("Faltou a URL na Lixeira para \(tarefa.origem.lastPathComponent).")
                continue
            }
            itensNaLixeira.insert(url)
            #expect(try Data(contentsOf: url) == bytes, "Original de \(tarefa.origem.lastPathComponent)")
        }
        #expect(itensNaLixeira.count == 8)
        try conferirSaidas(gravados, do: lote, em: bancada.pasta)
    }

    @Test("Se outro arquivo ocupa o nome escolhido, a gravação tenta o próximo")
    func corridaForcadaNoNomeLivre() throws {
        let bancada = try Bancada()
        let temporario = bancada.pasta.appendingPathComponent(".prumo-teste.jpg")
        let chegadaPrimeiro = Data("primeira saída".utf8)
        let chegadaDepois = Data("segunda saída".utf8)
        try chegadaDepois.write(to: temporario)
        var tentativas: [String] = []

        let saida = try Gravacao.moverParaNomeLivre(temporario, pasta: bancada.pasta, nome: "IMG_1.jpg") { de, para in
            tentativas.append(para.lastPathComponent)
            if tentativas.count == 1 {
                try chegadaPrimeiro.write(to: para, options: .withoutOverwriting)
            }
            try FileManager.default.moveItem(at: de, to: para)
        }

        #expect(tentativas == ["IMG_1.jpg", "IMG_1 2.jpg"])
        #expect(saida.lastPathComponent == "IMG_1 2.jpg")
        #expect(try Data(contentsOf: bancada.pasta.appendingPathComponent("IMG_1.jpg")) == chegadaPrimeiro)
        #expect(try Data(contentsOf: saida) == chegadaDepois)
        #expect(try FileManager.default.contentsOfDirectory(atPath: bancada.pasta.path).sorted() ==
                ["IMG_1 2.jpg", "IMG_1.jpg"])
    }

    @Test("Dezesseis conversões concorrentes gravam uma saída por original")
    func conversoesConcorrentes() async throws {
        let bancada = try Bancada()
        let lote = try (0..<16).map { indice in
            let subpasta = "origem-\(indice)"
            try FileManager.default.createDirectory(at: bancada.pasta.appendingPathComponent(subpasta),
                                                    withIntermediateDirectories: false)
            return try bancada.tarefa("\(subpasta)/IMG_1.png", tipo: .png, altura: 100 + 4 * indice)
        }
        let pasta = try Gravacao.criarPastaNova(em: bancada.pasta, idioma: .portugues)
        let largada = Largada(total: lote.count)

        let gravados = await withTaskGroup(of: (UUID, Result<Gravado, ErroDoPrumo>).self) { grupo in
            for tarefa in lote {
                grupo.addTask {
                    await largada.aguardar()
                    let resultado = Result { () throws(ErroDoPrumo) -> Gravado in
                        try Gravacao.converter(tarefa.origem, ficha: tarefa.ficha!, ajustes: ajustes,
                                               originais: .pastaNova, pastaNova: pasta)
                    }
                    return (tarefa.id, resultado)
                }
            }
            var gravados: [UUID: Gravado] = [:]
            for await (id, resultado) in grupo {
                if case .success(let gravado) = resultado {
                    gravados[id] = gravado
                } else if case .failure(let erro) = resultado {
                    Issue.record("Falha em uma conversão concorrente: \(erro).")
                }
            }
            return gravados
        }
        try conferirSaidas(gravados, do: lote, em: pasta)
    }

    @Test("Cópia intacta e conversão disputam o mesmo nome em Prontos")
    func copiaIntactaComConversao() async throws {
        let bancada = try Bancada()
        let copia = try bancada.tarefa("IMG_1.jpg", tipo: .jpeg, largura: 200, altura: 100, acao: .copiarIntacto)
        let conversao = try bancada.tarefa("IMG_1.png", tipo: .png, altura: 120)
        let fichaDaCopia = try #require(copia.ficha)
        #expect(RaioX.avaliar(fichaDaCopia, ajustes) == .noPrumo)
        let bytes = try Data(contentsOf: copia.origem)
        let pasta = try Gravacao.criarPastaNova(em: bancada.pasta, idioma: .portugues)

        let lote = [copia, conversao]
        let gravados = await rodarFila(lote, originais: .pastaNova, pasta: pasta, bancada: bancada)
        try conferirSaidas(gravados, do: lote, em: pasta)
        let arquivoCopiado = try #require(gravados[copia.id])
        #expect(try Data(contentsOf: arquivoCopiado.saida) == bytes)
    }
}

private let ajustes = AjustesDeImagem(formato: .jpeg, qualidade: 80, ladoMaximo: 200, metadados: .manter)

private final class Bancada {
    let pasta: URL
    private var naLixeira: [URL] = []

    init() throws {
        // Como em GravacaoTestes: PRUMO_VOLUME_DE_TESTE leva a disputa para um pendrive simulado.
        let base = ProcessInfo.processInfo.environment["PRUMO_VOLUME_DE_TESTE"].map { URL(fileURLWithPath: $0) }
        pasta = (base ?? FileManager.default.temporaryDirectory)
            .appendingPathComponent("prumo-colisao-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: pasta, withIntermediateDirectories: true)
    }

    deinit {
        for url in naLixeira { try? FileManager.default.removeItem(at: url) }
        try? FileManager.default.removeItem(at: pasta)
    }

    func limparDepois(_ url: URL?) {
        if let url { naLixeira.append(url) }
    }

    func tarefa(_ nome: String, tipo: UTType, largura: Int = 400, altura: Int,
                acao: TarefaDoLote.Acao = .converter(ajustes)) throws -> TarefaDoLote {
        let contexto = try #require(CGContext(data: nil, width: largura, height: altura, bitsPerComponent: 8,
                                              bytesPerRow: 0, space: CGColorSpaceCreateDeviceRGB(),
                                              bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue))
        contexto.setFillColor(CGColor(red: 0.82, green: 0.64, blue: 0.31, alpha: 1))
        contexto.fill(CGRect(x: 0, y: 0, width: largura, height: altura))
        let imagem = try #require(contexto.makeImage())
        let url = pasta.appendingPathComponent(nome)
        let destino = try #require(CGImageDestinationCreateWithURL(url as CFURL, tipo.identifier as CFString, 1, nil))
        CGImageDestinationAddImage(destino, imagem, nil)
        try #require(CGImageDestinationFinalize(destino), "Gravação de \(nome)")
        return TarefaDoLote(id: UUID(), origem: url, ficha: try Imagem.ficha(de: url), acao: acao)
    }

    func loteDeOito() throws -> [TarefaDoLote] {
        // Cada proporção deixa uma altura diferente depois de reduzir a largura de 400 para 200.
        var lote = [try tarefa("IMG_1.png", tipo: .png, altura: 100)]
        let podeGravarHEIC = Imagem.gravaveis.contains(.heic)
        let podeVariarCaixa = !FileManager.default.fileExists(atPath: pasta.appendingPathComponent("img_1.PNG").path)
        let targa = try #require(UTType("com.truevision.tga-image"))
        let arquivos: [(String, UTType)] = [
            ("IMG_1.jpg", .jpeg), ("IMG_1.tiff", .tiff), ("Img_1.TIF", .tiff),
            ("IMG_1.gif", .gif), ("IMG_1.bmp", .bmp),
            podeGravarHEIC ? ("IMG_1.heic", .heic) : ("IMG_1.dib", .bmp),
            podeVariarCaixa ? ("img_1.PNG", .png) : ("img_1.tga", targa)
        ]
        for (indice, (nome, tipo)) in arquivos.enumerated() {
            lote.append(try tarefa(nome, tipo: tipo, altura: 104 + 4 * indice))
        }
        return lote
    }
}

private actor Largada {
    let total: Int
    var esperas: [CheckedContinuation<Void, Never>] = []

    init(total: Int) { self.total = total }

    func aguardar() async {
        await withCheckedContinuation { espera in
            esperas.append(espera)
            if esperas.count == total {
                for espera in esperas { espera.resume() }
                esperas.removeAll()
            }
        }
    }
}

private func rodarFila(_ lote: [TarefaDoLote], originais: Originais, pasta: URL?,
                       bancada: Bancada) async -> [UUID: Gravado] {
    let execucao = Fila.rodar(lote, originais: originais, pastaNova: pasta, simultaneos: 8)
    var gravados: [UUID: Gravado] = [:]
    for await evento in execucao.eventos {
        guard case .terminou(let id, let resultado) = evento else { continue }
        switch resultado {
        case .success(let gravado):
            if case .naLixeira(let url) = gravado.original { bancada.limparDepois(url) }
            #expect(gravados.updateValue(gravado, forKey: id) == nil)
        case .failure(let erro):
            if case .originalForaDoLugar(let caminho) = erro, originais == .lixeira {
                bancada.limparDepois(URL(fileURLWithPath: caminho))
            }
            let nome = lote.first { $0.id == id }?.origem.lastPathComponent ?? id.uuidString
            Issue.record("Falha na fila para \(nome): \(erro).")
        }
    }
    return gravados
}

private func conferirSaidas(_ gravados: [UUID: Gravado], do lote: [TarefaDoLote], em pasta: URL) throws {
    let nomesNoDisco = try FileManager.default.contentsOfDirectory(atPath: pasta.path)
    let nomesGravados = Set(gravados.values.map { $0.saida.lastPathComponent })
    let nomesEsperados = Set((1...lote.count).map { $0 == 1 ? "img_1.jpg" : "img_1 \($0).jpg" })
    #expect(gravados.count == lote.count)
    #expect(nomesGravados.count == lote.count)
    #expect(Set(nomesGravados.map { $0.lowercased() }) == nomesEsperados)
    #expect(Set(nomesNoDisco) == nomesGravados)
    #expect(nomesNoDisco.allSatisfy { !$0.hasPrefix(".prumo-") })

    for tarefa in lote {
        guard let gravado = gravados[tarefa.id] else { continue }
        #expect(gravado.saida.deletingLastPathComponent().standardizedFileURL.path == pasta.standardizedFileURL.path)
        let ficha = try Imagem.ficha(de: gravado.saida)
        #expect(ficha.formato == .jpeg)
        #expect(ficha.largura == 200)
        let lida = try #require(tarefa.ficha)
        let alturaEsperada = lida.altura * 200 / lida.largura
        #expect(ficha.altura == alturaEsperada, "Saída de \(tarefa.origem.lastPathComponent)")
    }
}
