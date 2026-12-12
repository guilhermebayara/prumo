// O cuidado com os originais, testado em pastas temporárias de verdade (só no Mac: usa o ImageIO e
// a Lixeira). Roda com `swift test --scratch-path build/pacote`.
import CoreGraphics
import CryptoKit
import Foundation
import ImageIO
@testable import Motor
import Regras
import Testing
import UniformTypeIdentifiers

/// Pasta temporária própria de cada teste, apagada no fim.
private final class Bancada {
    let pasta: URL
    private var naLixeira: [URL] = []

    init() throws {
        let base = ProcessInfo.processInfo.environment["PRUMO_VOLUME_DE_TESTE"].map { URL(fileURLWithPath: $0) }
        pasta = (base ?? FileManager.default.temporaryDirectory)
            .appendingPathComponent("prumo-testes-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: pasta, withIntermediateDirectories: true)
    }

    deinit {
        try? FileManager.default.removeItem(at: pasta)
        for url in naLixeira { try? FileManager.default.removeItem(at: url) }
    }

    /// Lembra o que foi para a Lixeira, para limpar no fim.
    func limparDepois(_ url: URL?) { if let url { naLixeira.append(url) } }

    /// Grava uma imagem de teste, com GPS e EXIF, opcionalmente girada só em metadado.
    @discardableResult
    func imagem(_ nome: String, tipo: UTType = .jpeg, largura: Int = 400, altura: Int = 300,
                orientacao: Int = 1) throws -> URL {
        let contexto = try #require(CGContext(data: nil, width: largura, height: altura, bitsPerComponent: 8,
                                              bytesPerRow: 0, space: CGColorSpace(name: CGColorSpace.sRGB)!,
                                              bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue))
        contexto.setFillColor(CGColor(red: 0.82, green: 0.64, blue: 0.31, alpha: 1))
        contexto.fill(CGRect(x: 0, y: 0, width: largura, height: altura))
        contexto.setFillColor(CGColor(red: 0.08, green: 0.09, blue: 0.11, alpha: 1))
        contexto.fill(CGRect(x: largura / 4, y: altura / 4, width: largura / 2, height: altura / 2))
        let imagem = try #require(contexto.makeImage())

        let url = pasta.appendingPathComponent(nome)
        let destino = try #require(CGImageDestinationCreateWithURL(url as CFURL, tipo.identifier as CFString, 1, nil))
        let propriedades: [CFString: Any] = [
            kCGImagePropertyOrientation: orientacao,
            kCGImagePropertyGPSDictionary: [kCGImagePropertyGPSLatitude: -23.55, kCGImagePropertyGPSLatitudeRef: "S"] as [CFString: Any],
            kCGImagePropertyExifDictionary: [kCGImagePropertyExifDateTimeOriginal: "2026:12:05 21:30:00"] as [CFString: Any],
        ]
        CGImageDestinationAddImage(destino, imagem, propriedades as CFDictionary)
        #expect(CGImageDestinationFinalize(destino))
        return url
    }

    func nomes() -> Set<String> {
        Set((try? FileManager.default.contentsOfDirectory(atPath: pasta.path)) ?? [])
    }

    func nomes(em url: URL) -> Set<String> {
        Set((try? FileManager.default.contentsOfDirectory(atPath: url.path)) ?? [])
    }
}

private func conteudo(_ url: URL) throws -> Data { try Data(contentsOf: url) }

private let memorias = CatalogoDeReceitas.memorias.ajustes
/// Memórias com limite pequeno, para as imagens de teste saírem do prumo pelo tamanho.
private let pequeno = AjustesDeImagem(formato: .jpeg, qualidade: 80, ladoMaximo: 200, metadados: .manter)

@Suite("Leitura", .serialized)
struct LeituraTestes {
    @Test("Lê medidas, formato e GPS")
    func ficha() throws {
        let b = try Bancada()
        let url = try b.imagem("foto.jpg")
        let f = try Imagem.ficha(de: url)
        #expect(f.formato == .jpeg)
        #expect(f.largura == 400 && f.altura == 300)
        #expect(f.temGPS)
        #expect(f.bytes > 0)
    }

    @Test("Arquivo que não é imagem não abre")
    func naoImagem() throws {
        let b = try Bancada()
        let url = b.pasta.appendingPathComponent("texto.jpg")
        try Data("não sou imagem".utf8).write(to: url)
        #expect(throws: ErroDoPrumo.naoAbriu) { try Imagem.ficha(de: url) }
    }

    @Test("Foto girada em metadado sai de pé")
    func orientacao() throws {
        let b = try Bancada()
        let url = try b.imagem("girada.jpg", largura: 400, altura: 300, orientacao: 6)
        let f = try Imagem.ficha(de: url)
        #expect(f.giradaEmMetadado)
        let dados = try Imagem.codificar(url, ficha: f, ajustes: memorias)
        let saida = b.pasta.appendingPathComponent("saida.jpg")
        try dados.write(to: saida)
        let g = try Imagem.ficha(de: saida)
        #expect(g.largura == 300 && g.altura == 400)
        #expect(!g.giradaEmMetadado)
    }

    @Test("Remover metadados tira o GPS")
    func semGPS() throws {
        let b = try Bancada()
        let url = try b.imagem("foto.jpg")
        let f = try Imagem.ficha(de: url)
        var ajustes = memorias
        ajustes.metadados = .remover
        let saida = b.pasta.appendingPathComponent("limpa.jpg")
        try Imagem.codificar(url, ficha: f, ajustes: ajustes).write(to: saida)
        #expect(!(try Imagem.ficha(de: saida)).temGPS)

        ajustes.metadados = .manter
        let comGPS = b.pasta.appendingPathComponent("com.jpg")
        try Imagem.codificar(url, ficha: f, ajustes: ajustes).write(to: comGPS)
        #expect(try Imagem.ficha(de: comGPS).temGPS)
    }
}

@Suite("Originais", .serialized)
struct OriginaisTestes {
    @Test("Pasta nova: o original não muda e a saída vai para Prontos")
    func pastaNova() throws {
        let b = try Bancada()
        let url = try b.imagem("foto.png", tipo: .png)
        let antes = try conteudo(url)
        let f = try Imagem.ficha(de: url)
        let pasta = try Gravacao.criarPastaNova(em: b.pasta, idioma: .portugues)
        #expect(pasta.lastPathComponent == "Prontos")

        let gravado = try Gravacao.converter(url, ficha: f, ajustes: pequeno, originais: .pastaNova, pastaNova: pasta)
        #expect(gravado.original == .intacto)
        #expect(gravado.saida.lastPathComponent == "foto.jpg")
        #expect(gravado.saida.deletingLastPathComponent().lastPathComponent == "Prontos")
        #expect(try conteudo(url) == antes)
        #expect(b.nomes() == ["foto.png", "Prontos"])
        #expect(b.nomes(em: pasta) == ["foto.jpg"])
        #expect(try Imagem.ficha(de: gravado.saida).maiorLado == 200)
    }

    @Test("Pasta nova nunca reaproveita uma que já existe")
    func pastaNovaExistente() throws {
        let b = try Bancada()
        try FileManager.default.createDirectory(at: b.pasta.appendingPathComponent("Prontos"), withIntermediateDirectories: false)
        let pasta = try Gravacao.criarPastaNova(em: b.pasta, idioma: .portugues)
        #expect(pasta.lastPathComponent == "Prontos 2")
    }

    @Test("Soltar a mesma pasta de novo não traz as saídas do lote anterior")
    func leituraPulaSaidas() throws {
        let b = try Bancada()
        let url = try b.imagem("foto.png", tipo: .png)
        let f = try Imagem.ficha(de: url)
        let pasta = try Gravacao.criarPastaNova(em: b.pasta, idioma: .portugues)
        _ = try Gravacao.converter(url, ficha: f, ajustes: pequeno, originais: .pastaNova, pastaNova: pasta)
        #expect(Entrada.ehSaidaDoPrumo(pasta))

        // Uma pasta comum chamada Prontos, que o Prumo não criou, continua sendo lida.
        let daPessoa = b.pasta.appendingPathComponent("Sub/Prontos", isDirectory: true)
        try FileManager.default.createDirectory(at: daPessoa, withIntermediateDirectories: true)
        try FileManager.default.copyItem(at: url, to: daPessoa.appendingPathComponent("outra.png"))

        let lidos = Entrada.expandir([b.pasta]).map(\.lastPathComponent)
        #expect(lidos == ["foto.png", "outra.png"])
        // Solta diretamente, a pasta de saída vale.
        #expect(Entrada.expandir([pasta]).map(\.lastPathComponent) == ["foto.jpg"])
    }

    @Test("Dois arquivos com o mesmo nome de saída não se sobrescrevem")
    func colisao() throws {
        let b = try Bancada()
        let heicOuPng = try b.imagem("IMG_1.png", tipo: .png)
        let jpg = try b.imagem("IMG_1.jpg")
        let pasta = try Gravacao.criarPastaNova(em: b.pasta, idioma: .portugues)
        let a = try Gravacao.converter(heicOuPng, ficha: try Imagem.ficha(de: heicOuPng), ajustes: pequeno, originais: .pastaNova, pastaNova: pasta)
        let c = try Gravacao.converter(jpg, ficha: try Imagem.ficha(de: jpg), ajustes: pequeno, originais: .pastaNova, pastaNova: pasta)
        #expect(Set([a.saida.lastPathComponent, c.saida.lastPathComponent]) == ["IMG_1.jpg", "IMG_1 2.jpg"])
    }

    @Test("Lixeira: a saída fica ao lado e o original vai para a Lixeira")
    func lixeira() throws {
        let b = try Bancada()
        let url = try b.imagem("foto.png", tipo: .png)
        let antes = try conteudo(url)
        let gravado = try Gravacao.converter(url, ficha: try Imagem.ficha(de: url), ajustes: pequeno, originais: .lixeira, pastaNova: nil)
        guard case .naLixeira(let lixo) = gravado.original else {
            Issue.record("o original deveria estar na Lixeira")
            return
        }
        b.limparDepois(lixo)
        #expect(b.nomes() == ["foto.jpg"])
        if let lixo { #expect(try conteudo(lixo) == antes) }
    }

    @Test("Lixeira com o mesmo formato: a saída fica com o nome do original")
    func lixeiraMesmoNome() throws {
        let b = try Bancada()
        let url = try b.imagem("foto.jpg")
        let gravado = try Gravacao.converter(url, ficha: try Imagem.ficha(de: url), ajustes: pequeno, originais: .lixeira, pastaNova: nil)
        if case .naLixeira(let lixo) = gravado.original { b.limparDepois(lixo) }
        #expect(b.nomes() == ["foto.jpg"])
        #expect(try Imagem.ficha(de: url).maiorLado == 200)
    }

    @Test("Sobrescrever no mesmo formato troca no lugar, sem deixar temporário")
    func sobrescrever() throws {
        let b = try Bancada()
        let url = try b.imagem("foto.jpg")
        let gravado = try Gravacao.converter(url, ficha: try Imagem.ficha(de: url), ajustes: pequeno, originais: .sobrescrever, pastaNova: nil)
        #expect(gravado.original == .sobrescrito)
        #expect(b.nomes() == ["foto.jpg"])
        #expect(try Imagem.ficha(de: url).maiorLado == 200)
    }

    @Test("Sobrescrever com troca de formato manda o original para a Lixeira")
    func sobrescreverFormato() throws {
        let b = try Bancada()
        let url = try b.imagem("foto.png", tipo: .png)
        let gravado = try Gravacao.converter(url, ficha: try Imagem.ficha(de: url), ajustes: pequeno, originais: .sobrescrever, pastaNova: nil)
        guard case .naLixeira(let lixo) = gravado.original else {
            Issue.record("o original deveria estar na Lixeira")
            return
        }
        b.limparDepois(lixo)
        #expect(b.nomes() == ["foto.jpg"])
    }

    @Test("Formato que o Mac não grava: nada muda, nada sobra", arguments: [Originais.pastaNova, .lixeira, .sobrescrever])
    func falhaAntes(originais: Originais) throws {
        let b = try Bancada()
        let url = try b.imagem("foto.jpg")
        let antes = try conteudo(url)
        let pasta: URL? = try originais == .pastaNova ? Gravacao.criarPastaNova(em: b.pasta, idioma: .portugues) : nil
        #expect(throws: ErroDoPrumo.semSuporte(.jpeg)) {
            try Gravacao.converter(url, ficha: try Imagem.ficha(de: url), ajustes: pequeno,
                                   originais: originais, pastaNova: pasta, gravaveis: [])
        }
        #expect(try conteudo(url) == antes)
        #expect(b.nomes().filter { $0.hasPrefix(".prumo-") }.isEmpty)
        if let pasta { #expect(b.nomes(em: pasta).isEmpty) }
    }

    @Test("As datas do original passam para a saída")
    func datas() throws {
        let b = try Bancada()
        let url = try b.imagem("foto.jpg")
        let data = Date(timeIntervalSince1970: 1_700_000_000)
        try FileManager.default.setAttributes([.modificationDate: data, .creationDate: data], ofItemAtPath: url.path)
        let pasta = try Gravacao.criarPastaNova(em: b.pasta, idioma: .portugues)
        let gravado = try Gravacao.converter(url, ficha: try Imagem.ficha(de: url), ajustes: pequeno, originais: .pastaNova, pastaNova: pasta)
        let atributos = try FileManager.default.attributesOfItem(atPath: gravado.saida.path)
        #expect(atributos[.modificationDate] as? Date == data)
    }

    @Test("Cópia do que está no prumo não sobrescreve")
    func copiaIntacta() throws {
        let b = try Bancada()
        let url = try b.imagem("foto.jpg")
        let pasta = try Gravacao.criarPastaNova(em: b.pasta, idioma: .portugues)
        let primeira = try Gravacao.copiarIntacto(url, para: pasta)
        let segunda = try Gravacao.copiarIntacto(url, para: pasta)
        #expect(primeira.lastPathComponent == "foto.jpg")
        #expect(segunda.lastPathComponent == "foto 2.jpg")
    }
}

@Suite("Fila", .serialized)
struct FilaTestes {
    @Test("Roda tudo, avisa o começo e o fim de cada um")
    func rodar() async throws {
        let b = try Bancada()
        var tarefas: [TarefaDoLote] = []
        for i in 1...6 {
            let url = try b.imagem("foto\(i).jpg", largura: 300 + i, altura: 200)
            let acao: TarefaDoLote.Acao = i <= 4 ? .converter(pequeno) : .copiarIntacto
            tarefas.append(TarefaDoLote(id: UUID(), origem: url, ficha: try Imagem.ficha(de: url), acao: acao))
        }
        let pasta = try Gravacao.criarPastaNova(em: b.pasta, idioma: .portugues)
        var comecaram = 0
        var terminaram = 0
        for await evento in Fila.rodar(tarefas, originais: .pastaNova, pastaNova: pasta, simultaneos: 3).eventos {
            switch evento {
            case .comecou: comecaram += 1
            case .progresso: break
            case .terminou(_, let resultado):
                terminaram += 1
                #expect((try? resultado.get()) != nil)
            }
        }
        #expect(comecaram == 6 && terminaram == 6)
        #expect(b.nomes(em: pasta).count == 6)
    }
}

// MARK: Revisão dos originais (PR 8): os casos que a revisão de outra família pediu.

/// Disco de teste: a Lixeira é uma pasta dentro da bancada, e cada operação pode falhar.
private func discoDeTeste(_ b: Bancada) throws -> (disco: Disco, lixeira: URL) {
    let lixeira = b.pasta.appendingPathComponent("Lixeira de teste", isDirectory: true)
    try FileManager.default.createDirectory(at: lixeira, withIntermediateDirectories: true)
    var disco = Disco.real
    disco.pastaDoDiario = b.pasta.appendingPathComponent("Diario")
    disco.paraLixeira = { url in
        let destino = lixeira.appendingPathComponent(url.lastPathComponent)
        try FileManager.default.moveItem(at: url, to: destino)
        return destino
    }
    return (disco, lixeira)
}

private struct FalhaDeTeste: Error {}

private func temporarios(_ url: URL) -> [String] {
    ((try? FileManager.default.contentsOfDirectory(atPath: url.path)) ?? []).filter { $0.hasPrefix(".prumo-") }
}

@Suite("Revisão dos originais", .serialized)
struct RevisaoDosOriginaisTestes {
    @Test("Escrita que falha no meio não deixa pedaço", arguments: [Originais.pastaNova, .lixeira, .sobrescrever])
    func escritaParcial(originais: Originais) throws {
        let b = try Bancada()
        let url = try b.imagem("foto.jpg")
        let antes = try conteudo(url)
        let f = try Imagem.ficha(de: url)
        let pasta: URL? = try originais == .pastaNova ? Gravacao.criarPastaNova(em: b.pasta, idioma: .portugues) : nil
        var disco = Disco.real
        disco.escrever = { dados, destino in
            try destino.write(contentsOf: dados.prefix(dados.count / 2))
            throw FalhaDeTeste()
        }
        #expect(throws: ErroDoPrumo.naoGravou) {
            try Gravacao.converter(url, ficha: f, ajustes: pequeno, originais: originais, pastaNova: pasta,
                                   gravaveis: Imagem.gravaveis, disco: disco)
        }
        #expect(try conteudo(url) == antes)
        #expect(temporarios(pasta ?? b.pasta).isEmpty)
    }

    @Test("Escrita cortada sem erro não passa na conferência", arguments: [Originais.pastaNova, .lixeira, .sobrescrever])
    func escritaCortada(originais: Originais) throws {
        let b = try Bancada()
        let url = try b.imagem("foto.jpg")
        let antes = try conteudo(url)
        let f = try Imagem.ficha(de: url)
        let pasta: URL? = try originais == .pastaNova ? Gravacao.criarPastaNova(em: b.pasta, idioma: .portugues) : nil
        var disco = Disco.real
        disco.escrever = { dados, destino in try destino.write(contentsOf: dados.prefix(dados.count / 2)) }
        #expect(throws: ErroDoPrumo.conferenciaFalhou) {
            try Gravacao.converter(url, ficha: f, ajustes: pequeno, originais: originais, pastaNova: pasta,
                                   gravaveis: Imagem.gravaveis, disco: disco)
        }
        #expect(try conteudo(url) == antes)
        #expect(temporarios(pasta ?? b.pasta).isEmpty)
    }

    @Test("Conferência recusa imagem cortada e lado acima do limite")
    func conferencia() throws {
        let b = try Bancada()
        let url = try b.imagem("foto.jpg", largura: 201, altura: 100)
        let dados = try conteudo(url)
        #expect(Imagem.conferir(dados: dados, formato: .jpeg, maiorLado: 201))
        #expect(!Imagem.conferir(dados: dados, formato: .jpeg, maiorLado: 200))
        #expect(!Imagem.conferir(dados: dados, formato: .png, maiorLado: 201))
    }

    @Test("Lixeira: se a saída não entra no lugar, o original volta")
    func lixeiraDevolve() throws {
        let b = try Bancada()
        let url = try b.imagem("foto.png", tipo: .png)
        let antes = try conteudo(url)
        let f = try Imagem.ficha(de: url)
        var (disco, _) = try discoDeTeste(b)
        let real = disco.mover
        disco.mover = { de, para in
            if de.lastPathComponent.hasPrefix(".prumo-") { throw FalhaDeTeste() }
            try real(de, para)
        }
        #expect(throws: ErroDoPrumo.naoGravou) {
            try Gravacao.converter(url, ficha: f, ajustes: pequeno, originais: .lixeira, pastaNova: nil,
                                   gravaveis: Imagem.gravaveis, disco: disco)
        }
        #expect(try conteudo(url) == antes)
        #expect(temporarios(b.pasta).isEmpty)
    }

    @Test("Lixeira: se o original não volta, o erro diz onde ele está")
    func lixeiraNaoDevolve() throws {
        let b = try Bancada()
        let url = try b.imagem("foto.png", tipo: .png)
        let antes = try conteudo(url)
        let f = try Imagem.ficha(de: url)
        let (base, lixeira) = try discoDeTeste(b)
        var disco = base
        disco.mover = { _, _ in throw FalhaDeTeste() }
        let naLixeira = lixeira.appendingPathComponent("foto.png")
        #expect(throws: ErroDoPrumo.originalForaDoLugar(naLixeira.path)) {
            try Gravacao.converter(url, ficha: f, ajustes: pequeno, originais: .lixeira, pastaNova: nil,
                                   gravaveis: Imagem.gravaveis, disco: disco)
        }
        #expect(try conteudo(naLixeira) == antes)
        let avisos = Recuperacao.reconciliar(em: disco.pastaDoDiario, idioma: .portugues)
        let saida = b.pasta.appendingPathComponent("foto.jpg")
        #expect(avisos.count == 1 && avisos[0].contains(saida.path))
        #expect(try Imagem.ficha(de: saida).maiorLado == 200)
        #expect(temporarios(b.pasta).isEmpty)
        #expect(Recuperacao.reconciliar(em: disco.pastaDoDiario, idioma: .portugues).isEmpty)
    }

    @Test("Sobrescrever: troca que falha e tira o original do lugar devolve o original")
    func trocaDevolve() throws {
        let b = try Bancada()
        let url = try b.imagem("foto.jpg")
        let antes = try conteudo(url)
        let f = try Imagem.ficha(de: url)
        let deslocado = b.pasta.appendingPathComponent("deslocado.jpg")
        var disco = Disco.real
        disco.trocar = { original, _ in
            try FileManager.default.moveItem(at: original, to: deslocado)
            throw NSError(domain: NSCocoaErrorDomain, code: CocoaError.fileWriteUnknown.rawValue,
                          userInfo: ["NSFileOriginalItemLocationKey": deslocado])
        }
        #expect(throws: ErroDoPrumo.naoGravou) {
            try Gravacao.converter(url, ficha: f, ajustes: pequeno, originais: .sobrescrever, pastaNova: nil,
                                   gravaveis: Imagem.gravaveis, disco: disco)
        }
        #expect(try conteudo(url) == antes)
        #expect(temporarios(b.pasta).isEmpty)
    }

    @Test("Original que mudou depois da leitura não é tocado", arguments: [Originais.lixeira, .sobrescrever])
    func originalMudou(originais: Originais) throws {
        let b = try Bancada()
        let url = try b.imagem("foto.jpg", largura: 400)
        let f = try Imagem.ficha(de: url)
        try FileManager.default.removeItem(at: url)
        try b.imagem("foto.jpg", largura: 500)
        let depois = try conteudo(url)
        #expect(throws: ErroDoPrumo.originalMudou) {
            try Gravacao.converter(url, ficha: f, ajustes: pequeno, originais: originais, pastaNova: nil)
        }
        #expect(try conteudo(url) == depois)
        #expect(temporarios(b.pasta).isEmpty)
    }

    @Test("GPS só no XMP conta como metadado e sai com Remover")
    func gpsNoXMP() throws {
        let b = try Bancada()
        let contexto = try #require(CGContext(data: nil, width: 300, height: 200, bitsPerComponent: 8, bytesPerRow: 0,
                                              space: CGColorSpace(name: CGColorSpace.sRGB)!,
                                              bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue))
        contexto.setFillColor(CGColor(red: 0.5, green: 0.5, blue: 0.5, alpha: 1))
        contexto.fill(CGRect(x: 0, y: 0, width: 300, height: 200))
        let imagem = try #require(contexto.makeImage())
        let xmp = CGImageMetadataCreateMutable()
        #expect(CGImageMetadataSetValueMatchingImageProperty(xmp, kCGImagePropertyGPSDictionary,
                                                             kCGImagePropertyGPSLatitude, 23.55 as CFNumber))
        let url = b.pasta.appendingPathComponent("xmp.png")
        let destino = try #require(CGImageDestinationCreateWithURL(url as CFURL, UTType.png.identifier as CFString, 1, nil))
        CGImageDestinationAddImageAndMetadata(destino, imagem, xmp, nil)
        #expect(CGImageDestinationFinalize(destino))

        let f = try Imagem.ficha(de: url)
        #expect(f.temGPS)
        #expect(f.temMetadados)
        let soRemover = AjustesDeImagem(formato: nil, qualidade: 80, ladoMaximo: nil, metadados: .remover)
        #expect(RaioX.avaliar(f, soRemover, gravaveis: Imagem.gravaveis) != .noPrumo)
    }

    @Test("Pasta marcada só pelo arquivo escondido também fica de fora")
    func marcaPorArquivo() throws {
        let b = try Bancada()
        try b.imagem("foto.png", tipo: .png)
        let saida = b.pasta.appendingPathComponent("Prontos", isDirectory: true)
        try FileManager.default.createDirectory(at: saida, withIntermediateDirectories: false)
        try Data([1]).write(to: saida.appendingPathComponent(Entrada.arquivoDaMarca))
        try b.imagem("Prontos/velha.png", tipo: .png)
        #expect(Entrada.ehSaidaDoPrumo(saida))
        #expect(Entrada.expandir([b.pasta]).map(\.lastPathComponent) == ["foto.png"])
    }

    @Test("O mesmo arquivo solto duas vezes entra uma vez só")
    func semRepetidos() throws {
        let b = try Bancada()
        let url = try b.imagem("foto.png", tipo: .png)
        #expect(Entrada.expandir([b.pasta, url]).count == 1)
    }

    @Test("Parar a fila: os em andamento terminam e todos dão notícia")
    func pararAFila() async throws {
        let b = try Bancada()
        var tarefas: [TarefaDoLote] = []
        for i in 1...6 {
            let url = try b.imagem("foto\(i).jpg", largura: 300 + i, altura: 200)
            tarefas.append(TarefaDoLote(id: UUID(), origem: url, ficha: try Imagem.ficha(de: url), acao: .converter(pequeno)))
        }
        let pasta = try Gravacao.criarPastaNova(em: b.pasta, idioma: .portugues)
        let execucao = Fila.rodar(tarefas, originais: .pastaNova, pastaNova: pasta, simultaneos: 1)
        var terminaram = 0
        var cancelados = 0
        var prontos = 0
        for await evento in execucao.eventos {
            switch evento {
            case .comecou:
                execucao.cancelar()
            case .progresso: break
            case .terminou(_, let resultado):
                terminaram += 1
                switch resultado {
                case .success: prontos += 1
                case .failure(let erro): if erro == .cancelado { cancelados += 1 }
                }
            }
        }
        #expect(terminaram == 6)
        #expect(prontos >= 1)
        #expect(prontos + cancelados == 6)
        #expect(b.nomes(em: pasta).count == prontos)
    }
}

@Suite("Regressões do motor de lote")
struct MotorDeLoteTestes {
    @Test("Cada sucesso aponta para os pixels da sua origem", arguments: [Originais.pastaNova, .lixeira])
    func homonimos(modo: Originais) async throws {
        let b = try Bancada()
        let pasta: URL?
        let a: URL
        if modo == .pastaNova {
            pasta = try Gravacao.criarPastaNova(em: b.pasta, idioma: .portugues)
            try FileManager.default.createDirectory(at: b.pasta.appendingPathComponent("B"), withIntermediateDirectories: false)
            a = try b.imagem("B/foto.jpg", largura: 300, altura: 600)
        } else {
            pasta = nil
            a = try b.imagem("foto.png", tipo: .png, largura: 300, altura: 600)
        }
        let c = try b.imagem("foto.jpg", largura: 600, altura: 300)
        let tarefas = try [a, c].map {
            TarefaDoLote(id: UUID(), origem: $0, ficha: try Imagem.ficha(de: $0), acao: .converter(pequeno))
        }
        var destinos: Set<URL> = []
        for await evento in Fila.rodar(tarefas, originais: modo, pastaNova: pasta, simultaneos: 2).eventos {
            guard case let .terminou(id, resultado) = evento else { continue }
            let gravado = try resultado.get()
            if case let .naLixeira(url) = gravado.original { b.limparDepois(url) }
            let entrega = try Imagem.ficha(de: gravado.saida)
            #expect(entrega.largura == (id == tarefas[0].id ? 100 : 200))
            if modo == .lixeira, id == tarefas[1].id { #expect(gravado.saida == c) }
            destinos.insert(gravado.saida)
        }
        #expect(destinos.count == 2)
        #expect(temporarios(pasta ?? b.pasta).isEmpty)
    }

    @Test("O nome do JPEG fica reservado enquanto o original está na Lixeira")
    func duranteLixeira() throws {
        let b = try Bancada()
        let png = try b.imagem("foto.png", tipo: .png, largura: 300, altura: 600)
        let jpg = try b.imagem("foto.jpg", largura: 600, altura: 300)
        let ficha = try Imagem.ficha(de: png)
        let (base, _) = try discoDeTeste(b)
        var intercalado = base
        intercalado.paraLixeira = { origem in
            let guardado = try base.paraLixeira(origem)
            let outra = try Gravacao.converter(png, ficha: ficha, ajustes: pequeno, originais: .lixeira,
                                                pastaNova: nil, gravaveis: Imagem.gravaveis, disco: base)
            #expect(outra.saida.lastPathComponent == "foto 2.jpg")
            #expect(try Imagem.ficha(de: outra.saida).altura == 200)
            return guardado
        }
        let propria = try Gravacao.converter(jpg, ficha: Imagem.ficha(de: jpg), ajustes: pequeno, originais: .lixeira,
                                            pastaNova: nil, gravaveis: Imagem.gravaveis, disco: intercalado)
        #expect(propria.saida == jpg)
        #expect(try Imagem.ficha(de: jpg).largura == 200)
    }

    @Test("Uma segunda fila não troca a saída da primeira")
    func duasTrocas() throws {
        let b = try Bancada()
        let url = try b.imagem("foto.jpg")
        let ficha = try Imagem.ficha(de: url)
        var disco = Disco.real
        disco.trocar = { origem, novo in
            #expect(throws: ErroDoPrumo.originalMudou) {
                try Gravacao.converter(origem, ficha: ficha, ajustes: memorias, originais: .sobrescrever, pastaNova: nil)
            }
            return try Disco.real.trocar(origem, novo)
        }
        _ = try Gravacao.converter(url, ficha: ficha, ajustes: pequeno, originais: .sobrescrever, pastaNova: nil,
                                   gravaveis: Imagem.gravaveis, disco: disco)
        let publicada = try conteudo(url)
        #expect(throws: ErroDoPrumo.originalMudou) {
            try Gravacao.converter(url, ficha: ficha, ajustes: memorias, originais: .sobrescrever, pastaNova: nil)
        }
        #expect(try conteudo(url) == publicada)
        #expect(try Imagem.ficha(de: url).maiorLado == 200)
    }

    @Test("A publicação exclusiva preserva quem chegou depois da listagem")
    func destinoReocupado() throws {
        let b = try Bancada()
        let temp = try b.imagem("temp.jpg")
        let conteudoAnterior = Data("já estava aqui".utf8)
        let saida = try Gravacao.moverParaNomeLivre(temp, pasta: b.pasta, nome: "foto.jpg") { de, para in
            if para.lastPathComponent == "foto.jpg" { try conteudoAnterior.write(to: para, options: .withoutOverwriting) }
            try Disco.real.mover(de, para)
        }
        #expect(saida.lastPathComponent == "foto 2.jpg")
        #expect(try conteudo(b.pasta.appendingPathComponent("foto.jpg")) == conteudoAnterior)
    }

    @Test("Cópias intactas e conversões disputam os mesmos nomes")
    func copiaComConversao() async throws {
        let b = try Bancada()
        let pasta = try Gravacao.criarPastaNova(em: b.pasta, idioma: .portugues)
        var tarefas: [TarefaDoLote] = []
        for i in 0..<16 {
            let dir = b.pasta.appendingPathComponent("origem-\(i)")
            try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: false)
            let url = try b.imagem("origem-\(i)/foto.jpg", largura: 400 + i)
            tarefas.append(.init(id: UUID(), origem: url, ficha: try Imagem.ficha(de: url),
                                 acao: i.isMultiple(of: 2) ? .copiarIntacto : .converter(pequeno)))
        }
        var urls: Set<URL> = []
        for await evento in Fila.rodar(tarefas, originais: .pastaNova, pastaNova: pasta, simultaneos: 16).eventos {
            guard case let .terminou(id, resultado) = evento else { continue }
            let gravado = try resultado.get()
            let tarefa = try #require(tarefas.first { $0.id == id })
            if case .copiarIntacto = tarefa.acao {
                #expect(try conteudo(gravado.saida) == conteudo(tarefa.origem))
            } else {
                #expect(try Imagem.ficha(de: gravado.saida).largura == 200)
            }
            urls.insert(gravado.saida)
        }
        #expect(urls.count == tarefas.count)
        #expect(temporarios(pasta).isEmpty)
    }

    @Test("Remover no recorte de HEIC limpa o JPEG entregue")
    func gpsNoLoteMisto() async throws {
        let b = try Bancada()
        let jpeg = try b.imagem("convidado.jpg")
        var origens = [jpeg]
        if Imagem.gravaveis.contains(.heic) { origens.append(try b.imagem("principal.heic", tipo: .heic)) }
        var ajustes = CatalogoDeReceitas.heicParaJPEG.ajustes
        ajustes.metadados = .remover
        let tarefas = try origens.map { url in
            let ficha = try Imagem.ficha(de: url)
            #expect(ficha.temGPS)
            let veredito = RaioX.avaliar(ficha, ajustes)
            let acao: TarefaDoLote.Acao = veredito == .noPrumo ? .copiarIntacto : .converter(ajustes)
            return TarefaDoLote(id: UUID(), origem: url, ficha: ficha, acao: acao)
        }
        let pasta = try Gravacao.criarPastaNova(em: b.pasta, idioma: .portugues)
        var entregues = 0
        for await evento in Fila.rodar(tarefas, originais: .pastaNova, pastaNova: pasta).eventos {
            if case let .terminou(_, resultado) = evento {
                let saida = try Imagem.ficha(de: resultado.get().saida)
                #expect(saida.formato == .jpeg && !saida.temGPS)
                entregues += 1
            }
        }
        #expect(entregues == origens.count)
    }

    @Test("Uma troca depois do raio-x não leva as coordenadas da nova foto para Prontos")
    func gpsDepoisDaLeitura() throws {
        let b = try Bancada()
        let url = b.pasta.appendingPathComponent("foto.png")
        let limpos = try #require(Data(base64Encoded:
            "iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAIAAACQd1PeAAAADElEQVR4nGP4z8AAAAMBAQDJ/pLvAAAAAElFTkSuQmCC"))
        try limpos.write(to: url)
        let ficha = try Imagem.ficha(de: url)
        let ajustes = AjustesDeImagem(formato: .png, qualidade: 80, ladoMaximo: nil, metadados: .remover)
        #expect(RaioX.avaliar(ficha, ajustes) == .noPrumo)
        let outra = try b.imagem("com-gps.jpg")
        try conteudo(outra).write(to: url, options: .atomic)
        #expect(try Imagem.ficha(de: url).temGPS)
        let pasta = try Gravacao.criarPastaNova(em: b.pasta, idioma: .portugues)
        let tarefa = TarefaDoLote(id: UUID(), origem: url, ficha: ficha, acao: .copiarIntacto)
        #expect(Fila.executar(tarefa, originais: .pastaNova, pastaNova: pasta) == .failure(.originalMudou))
        #expect(b.nomes(em: pasta).isEmpty)
    }

    @Test("Uma versão substituída, mesmo de tamanho igual, invalida a cópia", arguments: [Originais.pastaNova, .lixeira])
    func versaoNaCopia(modo: Originais) throws {
        let b = try Bancada()
        let url = try b.imagem("foto.jpg")
        let ficha = try Imagem.ficha(de: url)
        let tarefa = TarefaDoLote(id: UUID(), origem: url, ficha: ficha, acao: .copiarIntacto)
        try conteudo(url).write(to: url, options: .atomic)
        let pasta = try Gravacao.criarPastaNova(em: b.pasta, idioma: .portugues)
        #expect(Fila.executar(tarefa, originais: modo, pastaNova: pasta) == .failure(.originalMudou))
        #expect(b.nomes(em: pasta).isEmpty)
    }

    @Test("Uma troca falha com o original no temporário ou com o caminho reocupado", arguments: [true, false])
    func localDeRecuperacao(reocupado: Bool) throws {
        let b = try Bancada()
        let url = try b.imagem("foto.jpg")
        let ficha = try Imagem.ficha(de: url)
        let original = try conteudo(url)
        let fora = b.pasta.appendingPathComponent("deslocado.jpg")
        var disco = Disco.real
        disco.trocar = { origem, temp in
            let deslocado = reocupado ? fora : temp
            try FileManager.default.removeItem(at: temp)
            try FileManager.default.moveItem(at: origem, to: deslocado)
            if reocupado { try Data("ocupante".utf8).write(to: origem) }
            throw NSError(domain: NSCocoaErrorDomain, code: CocoaError.fileWriteUnknown.rawValue,
                          userInfo: ["NSFileOriginalItemLocationKey": deslocado])
        }
        #expect(throws: reocupado ? ErroDoPrumo.originalForaDoLugar(fora.path) : .naoGravou) {
            try Gravacao.converter(url, ficha: ficha, ajustes: pequeno, originais: .sobrescrever,
                                   pastaNova: nil, gravaveis: Imagem.gravaveis, disco: disco)
        }
        #expect(try conteudo(reocupado ? fora : url) == original)
        if reocupado { #expect(try conteudo(url) == Data("ocupante".utf8)) }
    }

    @Test("O descarte preserva o arquivo de mesmo nome na pasta que tomou o lugar da original")
    func descartePreservaAlheioNaPastaTrocada() throws {
        let b = try Bancada()
        let pasta = try Gravacao.criarPastaNova(em: b.pasta, idioma: .portugues)
        let trabalho = try Temporario(em: pasta, extensao: "jpg")
        try FileManager.default.moveItem(at: pasta, to: b.pasta.appendingPathComponent("Renomeada"))
        try FileManager.default.createDirectory(at: pasta, withIntermediateDirectories: false)
        let alheio = Data("arquivo de outra pessoa".utf8)
        try alheio.write(to: trabalho.url, options: .withoutOverwriting)

        trabalho.descartar()

        #expect(try conteudo(trabalho.url) == alheio)
    }

    @Test("O descarte preserva quem ocupou o nome do temporário na própria pasta")
    func descartePreservaSubstituto() throws {
        let b = try Bancada()
        let trabalho = try Temporario(em: b.pasta, extensao: "jpg")
        let alheio = Data("substituto".utf8)
        try alheio.write(to: trabalho.url, options: .atomic)
        try trabalho.arquivo.write(contentsOf: Data("parcial".utf8))
        #expect(!trabalho.noLugar)

        trabalho.descartar()

        #expect(try conteudo(trabalho.url) == alheio)
    }

    @Test("A criação do temporário preserva quem chegou primeiro ao nome")
    func temporarioComNomeOcupado() throws {
        let b = try Bancada()
        let alheio = Data("já existia".utf8)
        var ocupado: URL?
        #expect(throws: ErroDoPrumo.naoGravou) {
            try Temporario(em: b.pasta, extensao: "mp4") { url in
                try alheio.write(to: url, options: .withoutOverwriting)
                ocupado = url
            }
        }
        let url = try #require(ocupado)
        #expect(try conteudo(url) == alheio)
    }

    @Test("O descarte acompanha a pasta renomeada durante uma escrita curta")
    func pastaRenomeada() throws {
        let b = try Bancada()
        let url = try b.imagem("foto.jpg")
        let pasta = try Gravacao.criarPastaNova(em: b.pasta, idioma: .portugues)
        let movida = b.pasta.appendingPathComponent("renomeada")
        var disco = Disco.real
        disco.escrever = { dados, temp in
            try temp.write(contentsOf: dados.prefix(20))
            try FileManager.default.moveItem(at: pasta, to: movida)
            throw CocoaError(.fileWriteOutOfSpace)
        }
        #expect(throws: ErroDoPrumo.naoGravou) {
            try Gravacao.converter(url, ficha: Imagem.ficha(de: url), ajustes: pequeno, originais: .pastaNova,
                                   pastaNova: pasta, gravaveis: Imagem.gravaveis, disco: disco)
        }
        #expect(temporarios(movida).isEmpty)
    }

    @Test("Links relativos e apelidos ficam fora da leitura e da cópia")
    func atalhos() throws {
        let b = try Bancada()
        let fm = FileManager.default
        let alvo = try b.imagem("alvo.jpg")
        let antes = try conteudo(alvo)
        let link = b.pasta.appendingPathComponent("link.jpg")
        let apelido = b.pasta.appendingPathComponent("apelido.jpg")
        try fm.createSymbolicLink(atPath: link.path, withDestinationPath: alvo.lastPathComponent)
        try URL.writeBookmarkData(alvo.bookmarkData(options: .suitableForBookmarkFile), to: apelido)
        let pasta = try Gravacao.criarPastaNova(em: b.pasta, idioma: .portugues)
        #expect(Entrada.expandir([link, apelido]).isEmpty)
        #expect(Entrada.expandir([b.pasta]).map(\.lastPathComponent) == ["alvo.jpg"])
        for atalho in [link, apelido] {
            #expect(throws: ErroDoPrumo.naoAbriu) { try Gravacao.copiarIntacto(atalho, para: pasta) }
        }
        #expect(try conteudo(alvo) == antes)
        #expect(b.nomes(em: pasta).isEmpty)
    }

    @Test("A cópia exclusiva toma o nome final e não cobre quem chegou antes")
    func copiaExclusiva() throws {
        let b = try Bancada()
        let destino = b.pasta.appendingPathComponent("foto.jpg")
        let primeiro = b.pasta.appendingPathComponent(".prumo-um.jpg")
        let segundo = b.pasta.appendingPathComponent(".prumo-dois.jpg")
        try Data("primeira saída".utf8).write(to: primeiro)
        try Data("segunda saída".utf8).write(to: segundo)

        try Disco.copiarComExclusividade(primeiro, para: destino)
        #expect(try conteudo(destino) == Data("primeira saída".utf8))
        #expect(try destino.resourceValues(forKeys: [.isHiddenKey]).isHidden == false)
        #expect(Recuperacao.ausente(primeiro))

        #expect(throws: CocoaError.self) { try Disco.copiarComExclusividade(segundo, para: destino) }
        #expect(try conteudo(destino) == Data("primeira saída".utf8))
        #expect(try conteudo(segundo) == Data("segunda saída".utf8))
    }

    @Test("Duas grafias do mesmo arquivo não ganham duas reservas de escrita")
    func reservaDeEscritaRespeitaACaixaDoVolume() throws {
        // Caso da revisão do Codex no PR 23, item 1.
        let b = try Bancada()
        let url = try b.imagem("Σ.jpg")
        let variante = b.pasta.appendingPathComponent("ς.jpg")
        let ficha = try Imagem.ficha(de: url)
        #expect(NomesDeSaida.livre("ς.jpg", existentes: ["Σ.jpg"]) == "ς 2.jpg")
        guard let versao = VersaoDoArquivo(variante), versao == ficha.versao else { return }
        let primeira = try Reservas.usar(url, ficha: ficha, escrita: true)
        defer { Reservas.liberar(primeira) }
        #expect(throws: ErroDoPrumo.originalMudou) {
            let segunda = try Reservas.usar(variante, ficha: ficha, escrita: true)
            Reservas.liberar(segunda)
        }
        // Um link físico é outro nome para o mesmo arquivo: a identidade também segura.
        let link = b.pasta.appendingPathComponent("outro.jpg")
        guard (try? FileManager.default.linkItem(at: url, to: link)) != nil else { return } // exFAT não tem.
        #expect(throws: ErroDoPrumo.originalMudou) {
            let terceira = try Reservas.usar(link, versao: try #require(VersaoDoArquivo(link)), escrita: true)
            Reservas.liberar(terceira)
        }
    }

    @Test("Erro devolvido depois de a troca acontecer não desfaz uma saída publicada", arguments: [Originais.lixeira, .pastaNova])
    func erroDepoisDaPublicacao(modo: Originais) throws {
        // Caso da revisão do Codex no PR 23, item 3: resposta ambígua de um volume de rede.
        let b = try Bancada()
        let origem = try b.imagem("foto.png", tipo: .png)
        let original = try conteudo(origem)
        let (base, lixeira) = try discoDeTeste(b)
        let pasta = try modo == .pastaNova ? Gravacao.criarPastaNova(em: b.pasta, idioma: .portugues) : b.pasta
        let destino = pasta.appendingPathComponent("foto.jpg")
        var disco = base
        disco.mover = { de, para in
            try Disco.real.mover(de, para)
            if para == destino { throw POSIXError(.ETIMEDOUT) }
        }
        // No exFAT não há RENAME_EXCL: a publicação é por cópia, com inode novo, e o motor não tem
        // como provar que a cópia é desta tarefa. Ali o erro injetado vira falha, com o original salvo.
        let x = pasta.appendingPathComponent("x"), y = pasta.appendingPathComponent("y")
        try Data([1]).write(to: x)
        defer { try? FileManager.default.removeItem(at: x); try? FileManager.default.removeItem(at: y) }
        guard renamex_np(x.path, y.path, UInt32(RENAME_EXCL)) == 0 else {
            #expect(throws: ErroDoPrumo.naoGravou) {
                try Gravacao.converter(origem, ficha: Imagem.ficha(de: origem), ajustes: pequeno, originais: modo,
                                       pastaNova: pasta, gravaveis: Imagem.gravaveis, disco: disco)
            }
            #expect(try conteudo(origem) == original)
            return
        }
        try FileManager.default.removeItem(at: y)
        let gravado = try Gravacao.converter(origem, ficha: Imagem.ficha(de: origem), ajustes: pequeno,
                                             originais: modo, pastaNova: pasta, gravaveis: Imagem.gravaveis, disco: disco)
        #expect(gravado.saida == destino)
        #expect(try Imagem.ficha(de: destino).maiorLado == 200)
        #expect(temporarios(pasta).isEmpty)
        if modo == .lixeira {
            #expect(try conteudo(lixeira.appendingPathComponent("foto.png")) == original)
            #expect(Recuperacao.reconciliar(em: base.pastaDoDiario, idioma: .portugues).isEmpty)
        } else {
            #expect(try conteudo(origem) == original)
        }
    }

    @Test("A Lixeira tenta de novo só enquanto o arquivo continua no lugar")
    func lixeiraEmSerie() throws {
        let b = try Bancada()
        let url = try b.imagem("foto.jpg")
        let fora = b.pasta.appendingPathComponent("fora.jpg")
        final class Contador { var n = 0 }
        let tentativas = Contador()
        let resultado = try Disco.paraLixeiraEmSerie(url) { url in
            tentativas.n += 1
            if tentativas.n == 1 { throw CocoaError(.fileWriteUnknown) }
            try FileManager.default.moveItem(at: url, to: fora)
            return fora
        }
        #expect(resultado == fora)
        #expect(tentativas.n == 2)

        let outro = try b.imagem("outro.jpg")
        tentativas.n = 0
        #expect(throws: CocoaError.self) {
            _ = try Disco.paraLixeiraEmSerie(outro) { url in
                tentativas.n += 1
                try FileManager.default.removeItem(at: url) // Saiu do lugar e ainda assim deu erro.
                throw CocoaError(.fileWriteUnknown)
            }
        }
        #expect(tentativas.n == 1)
    }

    // Casos da releitura do Codex no PR 23.

    @Test("Sobrescrever devolve a foto que outro app salvou no caminho depois da conferência")
    func trocaNoLugarPreservaFotoQueChegouDepoisDaConferencia() throws {
        let b = try Bancada()
        let origem = try b.imagem("foto.jpg")
        let outra = try b.imagem("outra.jpg", altura: 240)
        let bytesAlheios = try conteudo(outra)
        // Sem permuta no volume (exFAT), a troca no lugar ainda usa rename: decisão pendente do Gui.
        let x = b.pasta.appendingPathComponent("x"), y = b.pasta.appendingPathComponent("y")
        try Data([1]).write(to: x)
        try Data([2]).write(to: y)
        guard renamex_np(x.path, y.path, UInt32(RENAME_SWAP)) == 0 else { return }
        var disco = Disco.real
        disco.trocar = { original, novo in
            try bytesAlheios.write(to: original, options: .atomic)
            return try Disco.real.trocar(original, novo)
        }
        let ficha = try Imagem.ficha(de: origem)
        #expect(throws: ErroDoPrumo.originalMudou) {
            try Gravacao.converter(origem, ficha: ficha, ajustes: pequeno, originais: .sobrescrever, pastaNova: nil,
                                   gravaveis: Imagem.gravaveis, disco: disco)
        }
        #expect(try conteudo(origem) == bytesAlheios)
        #expect(temporarios(b.pasta).isEmpty)
    }

    @Test("A Lixeira devolve a foto que outro app salvou no caminho depois da conferência")
    func lixeiraDevolveFotoQueChegouDepois() throws {
        let b = try Bancada()
        let origem = try b.imagem("foto.png", tipo: .png)
        let outra = try b.imagem("outra.png", tipo: .png, altura: 240)
        let bytesAlheios = try conteudo(outra)
        var (disco, _) = try discoDeTeste(b)
        let base = disco
        disco.paraLixeira = { url in
            try bytesAlheios.write(to: url, options: .atomic)
            return try base.paraLixeira(url)
        }
        #expect(throws: ErroDoPrumo.originalMudou) {
            try Gravacao.converter(origem, ficha: Imagem.ficha(de: origem), ajustes: pequeno, originais: .lixeira,
                                   pastaNova: nil, gravaveis: Imagem.gravaveis, disco: disco)
        }
        #expect(try conteudo(origem) == bytesAlheios)
        #expect(!FileManager.default.fileExists(atPath: b.pasta.appendingPathComponent("foto.jpg").path))
        #expect(temporarios(b.pasta).isEmpty)
    }

    @Test("Erro do disco com uma cópia de bytes iguais feita por outro processo não vira sucesso",
          arguments: [Originais.lixeira, .pastaNova])
    func erroComCopiaIdenticaAlheia(modo: Originais) throws {
        let b = try Bancada()
        let origem = try b.imagem("foto.png", tipo: .png)
        let original = try conteudo(origem)
        var (disco, lixeira) = try discoDeTeste(b)
        let pasta = try modo == .pastaNova ? Gravacao.criarPastaNova(em: b.pasta, idioma: .portugues) : b.pasta
        let destino = pasta.appendingPathComponent("foto.jpg")
        disco.mover = { de, para in
            if para == destino {
                try FileManager.default.copyItem(at: de, to: para)
                try FileManager.default.removeItem(at: de)
                throw POSIXError(.ETIMEDOUT)
            }
            try Disco.real.mover(de, para)
        }
        #expect(throws: ErroDoPrumo.naoGravou) {
            try Gravacao.converter(origem, ficha: Imagem.ficha(de: origem), ajustes: pequeno,
                                   originais: modo, pastaNova: pasta, gravaveis: Imagem.gravaveis, disco: disco)
        }
        #expect(try conteudo(origem) == original)
        if modo == .lixeira {
            #expect(!FileManager.default.fileExists(atPath: lixeira.appendingPathComponent("foto.png").path))
        }
    }

    @Test("A reabertura tira o oculto de uma saída que já estava inteira")
    func recuperacaoDepoisDeEscreverTudoTiraOculto() throws {
        let b = try Bancada()
        let origem = try b.imagem("foto.png", tipo: .png)
        let destino = b.pasta.appendingPathComponent("foto.jpg")
        let (disco, _) = try discoDeTeste(b)
        let ficha = try Imagem.ficha(de: origem)
        let dados = try Imagem.codificar(origem, ficha: ficha, ajustes: pequeno, gravaveis: Imagem.gravaveis)
        let temp = b.pasta.appendingPathComponent(".prumo-teste.jpg")
        try dados.write(to: temp)
        var r = RegistroDaLixeira(origem: origem, versao: try #require(ficha.versao),
                                  temporario: temp, destino: destino,
                                  assinatura: Data(SHA256.hash(data: dados)))
        do {
            let diario = try Recuperacao.Diario(em: disco.pastaDoDiario)
            try diario.salvar(r)
            r.lixeira = try disco.paraLixeira(origem)
            try diario.salvar(r)
        }
        try dados.write(to: destino)
        try #require(chflags(destino.path, UInt32(UF_HIDDEN)) == 0)
        _ = Recuperacao.reconciliar(em: disco.pastaDoDiario, idioma: .portugues)
        let atual = URL(fileURLWithPath: destino.path)
        #expect(try atual.resourceValues(forKeys: [.isHiddenKey]).isHidden == false)
        #expect(try conteudo(destino) == dados)
    }

    @Test("A Lixeira não tenta de novo numa foto que chegou ao caminho depois do erro")
    func lixeiraNaoRepeteEmUmaFotoSubstituta() throws {
        let b = try Bancada()
        let origem = try b.imagem("foto.jpg")
        let outra = try b.imagem("outra.jpg", altura: 240)
        let bytesAlheios = try conteudo(outra)
        let fora = b.pasta.appendingPathComponent("lixeira.jpg")
        var tentativas = 0
        _ = try? Disco.paraLixeiraEmSerie(origem) { url in
            tentativas += 1
            if tentativas == 1 {
                try bytesAlheios.write(to: url, options: .atomic)
                throw POSIXError(.EBUSY)
            }
            try FileManager.default.moveItem(at: url, to: fora)
            return fora
        }
        #expect(tentativas == 1)
        #expect(try conteudo(origem) == bytesAlheios)
    }

    /// O que a queda deixou no nome final enquanto o original estava na Lixeira.
    enum RestoNoDestino: String, CaseIterable { case vazio, parcial, alheio, maior }

    @Test("Reabertura depois de uma queda no meio da cópia exclusiva", arguments: RestoNoDestino.allCases, [false, true])
    func quedaDuranteCopia(resto: RestoNoDestino, mesmoNome: Bool) throws {
        // mesmoNome cobre o item 5 da revisão do Codex no PR 23: foto.jpg continua foto.jpg.
        let b = try Bancada()
        let origem = try mesmoNome ? b.imagem("foto.jpg") : b.imagem("foto.png", tipo: .png)
        let destino = b.pasta.appendingPathComponent("foto.jpg")
        let (base, lixeira) = try discoDeTeste(b)
        let antes = try conteudo(origem)
        let ficha = try Imagem.ficha(de: origem)
        let dados = try Imagem.codificar(origem, ficha: ficha, ajustes: pequeno, gravaveis: Imagem.gravaveis)
        let temporario = b.pasta.appendingPathComponent(
            NomesDeSaida.temporario(identificador: UUID().uuidString, extensao: "jpg"))
        try dados.write(to: temporario, options: .withoutOverwriting)

        // O mesmo registro que a gravação deixa antes de mandar o original para a Lixeira.
        var registro = RegistroDaLixeira(origem: origem, versao: try #require(ficha.versao),
                                         temporario: temporario, destino: destino,
                                         assinatura: Data(SHA256.hash(data: dados)))
        do {
            // O diário solta o bloqueio ao sair deste trecho, como um processo que caiu.
            let diario = try Recuperacao.Diario(em: base.pastaDoDiario)
            try diario.salvar(registro)
            registro.lixeira = try base.paraLixeira(origem)
            try diario.salvar(registro)
        }

        let ocupante: Data
        switch resto {
        case .vazio: ocupante = Data()
        case .parcial: ocupante = dados.prefix(dados.count / 2)
        case .alheio: ocupante = Data(repeating: 7, count: dados.count / 2)
        case .maior: ocupante = dados + Data("sobra".utf8)
        }
        try ocupante.write(to: destino, options: .withoutOverwriting)

        let avisos = Recuperacao.reconciliar(em: base.pastaDoDiario, idioma: .portugues)
        #expect(avisos.count == 1)
        #expect(try conteudo(lixeira.appendingPathComponent(origem.lastPathComponent)) == antes)
        if resto == .parcial {
            #expect(avisos.first?.contains("preservado") == true)
            #expect(try conteudo(destino) == dados)
            #expect(temporarios(b.pasta).isEmpty)
            #expect(Recuperacao.reconciliar(em: base.pastaDoDiario, idioma: .portugues).isEmpty)
        } else {
            // Sem ser o começo dos bytes conferidos, nada no destino é desta publicação. Um arquivo
            // vazio não diz de quem é, e também fica para a pessoa decidir.
            #expect(avisos.first?.contains("pendente") == true)
            #expect(try conteudo(destino) == ocupante)
            #expect(try conteudo(temporario) == dados)
        }
    }

    @Test("Reabertura depois da remoção e antes do retorno da Lixeira", arguments: [true, false])
    func quedaDuranteLixeira(destinoOcupado: Bool) throws {
        let b = try Bancada()
        let origem = try b.imagem("foto.png", tipo: .png)
        let destino = b.pasta.appendingPathComponent("foto.jpg")
        let (base, lixeira) = try discoDeTeste(b)
        let antes = try conteudo(origem)
        var disco = base
        disco.paraLixeira = { url in
            _ = try base.paraLixeira(url)
            throw FalhaDeTeste() // O sistema moveu a entrada e não devolveu a URL.
        }
        do {
            _ = try Gravacao.converter(origem, ficha: Imagem.ficha(de: origem), ajustes: pequeno,
                                       originais: .lixeira, pastaNova: nil, gravaveis: Imagem.gravaveis, disco: disco)
            Issue.record("A troca deveria ter sido interrompida")
        } catch ErroDoPrumo.trocaIncerta { }
        let vizinho = Data("ocupante".utf8)
        if destinoOcupado { try vizinho.write(to: destino, options: .withoutOverwriting) }
        let avisos = Recuperacao.reconciliar(em: base.pastaDoDiario, idioma: .portugues)
        #expect(avisos.count == 1)
        #expect(try conteudo(lixeira.appendingPathComponent("foto.png")) == antes)
        if destinoOcupado {
            #expect(avisos[0].contains("pendente"))
            #expect(try conteudo(destino) == vizinho)
            #expect(temporarios(b.pasta).count == 1)
            try FileManager.default.removeItem(at: destino)
            #expect(Recuperacao.reconciliar(em: base.pastaDoDiario, idioma: .portugues).count == 1)
        }
        #expect(try Imagem.ficha(de: destino).maiorLado == 200)
        #expect(temporarios(b.pasta).isEmpty)
        #expect(Recuperacao.reconciliar(em: base.pastaDoDiario, idioma: .portugues).isEmpty)
    }

    @Test("A tarefa 37 falha e a fila entrega os 200 IDs uma vez")
    func falhaEntreDuzentas() async throws {
        let b = try Bancada()
        let modelo = try b.imagem("modelo.jpg")
        let pasta = try Gravacao.criarPastaNova(em: b.pasta, idioma: .portugues)
        var tarefas: [TarefaDoLote] = []
        for i in 1...200 {
            let url = b.pasta.appendingPathComponent("foto-\(i).jpg")
            try FileManager.default.copyItem(at: modelo, to: url)
            let ficha = try Imagem.ficha(de: url)
            tarefas.append(.init(id: UUID(), origem: url, ficha: ficha, acao: .converter(pequeno)))
            if i == 37 { try FileManager.default.removeItem(at: url) }
        }
        var fins: [UUID: Int] = [:]
        var falhas: Set<UUID> = []
        for await evento in Fila.rodar(tarefas, originais: .pastaNova, pastaNova: pasta).eventos {
            if case let .terminou(id, resultado) = evento {
                fins[id, default: 0] += 1
                if case .failure(let erro) = resultado {
                    falhas.insert(id)
                    if id != tarefas[36].id {
                        let nome = tarefas.first { $0.id == id }?.origem.lastPathComponent ?? id.uuidString
                        Issue.record("Falha inesperada em \(nome): \(erro).")
                    }
                }
            }
        }
        #expect(fins == Dictionary(uniqueKeysWithValues: tarefas.map { ($0.id, 1) }))
        #expect(falhas == [tarefas[36].id])
        #expect(b.nomes(em: pasta).filter { $0.hasSuffix(".jpg") }.count == 199)
    }
}
