// O cuidado com os originais, testado em pastas temporárias de verdade (só no Mac: usa o ImageIO e
// a Lixeira). Roda com `swift test --scratch-path build/pacote`.
import CoreGraphics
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
        pasta = FileManager.default.temporaryDirectory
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
            try dados.prefix(dados.count / 2).write(to: destino)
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
        disco.escrever = { dados, destino in try dados.prefix(dados.count / 2).write(to: destino) }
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
        #expect(temporarios(b.pasta).isEmpty)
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
