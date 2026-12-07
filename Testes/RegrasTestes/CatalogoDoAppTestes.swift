// O catálogo de textos do app (App/Recursos/Localizable.xcstrings) conferido pelo pacote, para que
// a falta de uma tradução apareça nos testes da nuvem, sem precisar compilar o app no Mac.
import Foundation
import Testing

private let raiz = URL(fileURLWithPath: #filePath)
    .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()

/// Chave do catálogo e a tradução em inglês.
private func lerCatalogo() throws -> [String: String] {
    let dados = try Data(contentsOf: raiz.appendingPathComponent("App/Recursos/Localizable.xcstrings"))
    let json = try #require(try JSONSerialization.jsonObject(with: dados) as? [String: Any])
    #expect(json["sourceLanguage"] as? String == "pt-BR")
    let strings = try #require(json["strings"] as? [String: Any])
    var resultado: [String: String] = [:]
    for (chave, valor) in strings {
        let entrada = valor as? [String: Any]
        let localizacoes = entrada?["localizations"] as? [String: Any]
        let ingles = (localizacoes?["en"] as? [String: Any])?["stringUnit"] as? [String: Any]
        #expect(ingles?["state"] as? String == "translated", "\(chave) sem inglês pronto")
        // Sem o português explícito, o Xcode não gera pt-BR.lproj e o app abre em inglês mesmo
        // num Mac em português, porque a região de desenvolvimento é inglês (PR 10, conferido no Mac).
        let portugues = (localizacoes?["pt-BR"] as? [String: Any])?["stringUnit"] as? [String: Any]
        #expect(portugues?["state"] as? String == "translated", "\(chave) sem pt-BR explícito")
        #expect(portugues?["value"] as? String == chave, "\(chave) com pt-BR diferente da chave")
        resultado[chave] = ingles?["value"] as? String ?? ""
    }
    return resultado
}

/// Os marcadores de formato na ordem em que aparecem: %@, %lld, %%.
private func marcadores(_ texto: String) -> [String] {
    var achados: [String] = []
    var resto = Substring(texto)
    while let i = resto.firstIndex(of: "%") {
        let depois = resto[resto.index(after: i)...]
        if let marcador = ["@", "lld", "ld", "d", "%"].first(where: { depois.hasPrefix($0) }) {
            achados.append("%" + marcador)
            resto = depois.dropFirst(marcador.count)
        } else {
            resto = depois
        }
    }
    return achados
}

/// Os textos fixos do código do app que passam pelo catálogo: o literal de Text, Button, Toggle,
/// Label, TextField, ContentUnavailableView, CommandMenu, help, accessibilityLabel,
/// String(localized:) e dos rótulos da ficha. Interpolação vira %@, ou %lld quando é conta.
private func textosDoApp() throws -> Set<String> {
    let padrao = try NSRegularExpression(pattern:
        #"(?:(?<![A-Za-z])(?:Text|Button|Toggle|Label|TextField|ContentUnavailableView|CommandMenu|help|accessibilityLabel|item)\(|String\(localized:)\s*"((?:[^"\\]|\\.)*)""#)
    var textos = Set<String>()
    let arquivos = FileManager.default.enumerator(at: raiz.appendingPathComponent("App"), includingPropertiesForKeys: nil)
    while let arquivo = arquivos?.nextObject() as? URL {
        guard arquivo.pathExtension == "swift" else { continue }
        let codigo = try String(contentsOf: arquivo, encoding: .utf8)
        let linhas = codigo.split(separator: "\n", omittingEmptySubsequences: false)
            .filter { !$0.trimmingCharacters(in: .whitespaces).hasPrefix("//") && !$0.contains("#Preview") }
        let texto = linhas.joined(separator: "\n") as NSString
        for achado in padrao.matches(in: texto as String, range: NSRange(location: 0, length: texto.length)) {
            var literal = texto.substring(with: achado.range(at: 1))
            literal = literal.replacingOccurrences(of: #"\\\(indice[^)]*\)"#, with: "%lld", options: .regularExpression)
            literal = literal.replacingOccurrences(of: #"\\\([^)]*\)"#, with: "%@", options: .regularExpression)
            textos.insert(literal)
        }
    }
    return textos
}

@Suite("Catálogo de textos do app")
struct CatalogoDoAppTestes {
    @Test("Toda chave tem inglês e os mesmos marcadores")
    func ingles() throws {
        let catalogo = try lerCatalogo()
        #expect(catalogo.count > 30)
        for (chave, ingles) in catalogo {
            #expect(!ingles.isEmpty, "\(chave) sem inglês")
            #expect(marcadores(chave) == marcadores(ingles), "\(chave) e \(ingles) com marcadores diferentes")
        }
    }

    @Test("Todo texto fixo do app está no catálogo")
    func cobertura() throws {
        let catalogo = try lerCatalogo()
        let textos = try textosDoApp()
        #expect(textos.count > 30)
        let faltando = textos.filter { catalogo[$0] == nil }.sorted()
        #expect(faltando.isEmpty, "Fora do catálogo: \(faltando)")
    }

    @Test("Nenhuma chave sobrando no catálogo")
    func semSobra() throws {
        let catalogo = try lerCatalogo()
        let textos = try textosDoApp()
        let sobrando = catalogo.keys.filter { !textos.contains($0) }.sorted()
        #expect(sobrando.isEmpty, "Sem uso no código: \(sobrando)")
    }
}
