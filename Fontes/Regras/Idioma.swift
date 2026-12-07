// Os dois idiomas do Prumo: inglês e português do Brasil (docs/decisoes.md, 07/12). O app segue
// o idioma do sistema. Os textos da interface ficam no catálogo do app
// (App/Recursos/Localizable.xcstrings); os textos que nascem aqui, nas regras, recebem o idioma
// de quem chama, para que os testes confiram os dois sem depender do Mac em que rodam.

public enum Idioma: String, CaseIterable, Sendable {
    case portugues = "pt-BR"
    case ingles = "en"

    /// O idioma a partir de uma lista de preferência, como as localizações que o sistema escolheu
    /// para o app. Vale o primeiro da lista que for português ou inglês, em qualquer variante
    /// ("pt-PT" e "pt" contam como português, "en-GB" como inglês). Sem nenhum dos dois, inglês,
    /// a mesma volta que o sistema faz pela região de desenvolvimento do app.
    public static func escolher(_ preferidos: [String]) -> Idioma {
        for codigo in preferidos {
            let lingua = codigo.lowercased().split(whereSeparator: { $0 == "-" || $0 == "_" }).first ?? ""
            if lingua == "pt" { return .portugues }
            if lingua == "en" { return .ingles }
        }
        return .ingles
    }

    /// Escolhe entre o texto em português e o texto em inglês.
    @inlinable
    public func texto(_ portugues: String, _ ingles: String) -> String {
        self == .portugues ? portugues : ingles
    }
}
