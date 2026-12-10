// Receitas de imagem. As iniciais vêm do conceito (guilhermebayara/oficinateste,
// src/data/recipes.ts), reescritas aqui. O destino de cada receita no conceito (pasta fixa) não
// vem: o Prumo grava sempre numa pasta nova ao lado do lote, salvo escolha da pessoa no lote.

public enum Metadados: String, Sendable, Codable, Hashable, CaseIterable {
    case manter, remover
}

/// O que fazer com os originais depois da receita (Gui, 07/12: "por padrao sempre pasta nova").
public enum Originais: String, Sendable, Codable, Hashable, CaseIterable {
    /// Grava numa pasta nova ao lado do lote e não toca no original. O padrão.
    case pastaNova
    /// Grava ao lado do original e manda o original para a Lixeira.
    case lixeira
    /// Grava no lugar do original. Quando o formato muda, o original vai para a Lixeira.
    case sobrescrever
}

public struct AjustesDeImagem: Sendable, Codable, Hashable {
    /// Formato de saída. Sem formato, cada arquivo fica no formato em que chegou.
    public var formato: FormatoDeImagem?
    /// De 50 a 100. Só vale para formato com perda.
    public var qualidade: Int
    /// Maior lado em pixels. Sem limite, mantém o tamanho.
    public var ladoMaximo: Int?
    public var metadados: Metadados
    /// Nesta receita a mudança de formato se aplica apenas a origens HEIC.
    public var soHEIC: Bool

    public init(formato: FormatoDeImagem?, qualidade: Int, ladoMaximo: Int?, metadados: Metadados, soHEIC: Bool = false) {
        self.formato = formato
        self.qualidade = min(max(qualidade, 50), 100)
        self.ladoMaximo = ladoMaximo
        self.metadados = metadados
        self.soHEIC = soHEIC
    }

    /// Ajustes de quem começa sem receita: tudo mantido, só o raio-x.
    public static let semReceita = AjustesDeImagem(formato: nil, qualidade: 85, ladoMaximo: nil, metadados: .manter)

    /// O formato em que um arquivo sai.
    public func formatoDeSaida(para origem: FormatoDeImagem) -> FormatoDeImagem {
        if soHEIC { return origem == .heic ? formato ?? .jpeg : origem }
        return formato ?? origem
    }

    /// Lados máximos que o painel oferece.
    public static let ladosOferecidos: [Int] = [3840, 2400, 1920, 1600, 1080]
}

/// Campo dos ajustes, para marcar o que foi mexido à mão no lote (o ponto de latão).
public enum CampoDosAjustes: String, Sendable, Hashable, CaseIterable {
    case formato, qualidade, ladoMaximo, metadados
    case codecDoVideo, qualidadeDoVideo

    /// Os campos em que os ajustes do lote diferem da receita.
    public static func diferentes(_ lote: AjustesDeImagem, _ receita: AjustesDeImagem) -> Set<CampoDosAjustes> {
        var campos = Set<CampoDosAjustes>()
        if lote.formato != receita.formato { campos.insert(.formato) }
        if lote.qualidade != receita.qualidade { campos.insert(.qualidade) }
        if lote.ladoMaximo != receita.ladoMaximo { campos.insert(.ladoMaximo) }
        if lote.metadados != receita.metadados { campos.insert(.metadados) }
        return campos
    }

    /// O mesmo para os ajustes de vídeo.
    public static func diferentes(video lote: AjustesDeVideo?, _ receita: AjustesDeVideo?) -> Set<CampoDosAjustes> {
        guard let lote, let receita else { return [] }
        var campos = Set<CampoDosAjustes>()
        if lote.codec != receita.codec { campos.insert(.codecDoVideo) }
        if lote.qualidade != receita.qualidade { campos.insert(.qualidadeDoVideo) }
        return campos
    }
}

public struct Receita: Sendable, Identifiable, Hashable {
    public let id: String
    private let nomePortugues: String
    private let nomeIngles: String
    private let resumoPortugues: String
    private let resumoIngles: String
    public let ajustes: AjustesDeImagem
    /// Perfil de tela. Receita com ele é de vídeo: as imagens do lote ficam como estão.
    public let video: AjustesDeVideo?
    /// O ambiente onde a receita mora: a favorita abre nele.
    public let ambiente: Ambiente
    /// Sigla em latão no trilho, quando a receita é favorita.
    public let sigla: String

    public init(id: String, nome: (String, String), resumo: (String, String), ajustes: AjustesDeImagem,
                video: AjustesDeVideo? = nil, ambiente: Ambiente = .bancada, sigla: String = "") {
        self.id = id
        self.video = video
        self.ambiente = ambiente
        self.sigla = sigla
        nomePortugues = nome.0
        nomeIngles = nome.1
        resumoPortugues = resumo.0
        resumoIngles = resumo.1
        self.ajustes = ajustes
    }

    public func nome(_ idioma: Idioma) -> String { idioma.texto(nomePortugues, nomeIngles) }
    public func resumo(_ idioma: Idioma) -> String { idioma.texto(resumoPortugues, resumoIngles) }

    /// O tipo de arquivo que a receita trata.
    public var tipo: TipoDeArquivo { video == nil ? .imagem : .video }

    /// Ficha curta em mono, como no cartão da receita: "JPEG · 2400 px · 82".
    public func ficha(_ idioma: Idioma) -> String {
        if let video {
            return [video.codec.nome, "MP4", "AAC 48 kHz", idioma.texto("SDR de 8 bits", "8-bit SDR"), "\(video.qualidade)"]
                .joined(separator: " · ")
        }
        var partes: [String] = []
        if ajustes.soHEIC {
            partes.append(idioma.texto("só HEIC", "HEIC only"))
        }
        partes.append(ajustes.formato?.nome ?? idioma.texto("formato mantido", "same format"))
        if let lado = ajustes.ladoMaximo { partes.append("\(Numeros.inteiro(lado, idioma)) px") }
        if ajustes.formato?.comPerda ?? true { partes.append("\(ajustes.qualidade)") }
        partes.append(ajustes.metadados == .manter
            ? idioma.texto("metadados mantidos", "metadata kept")
            : idioma.texto("sem metadados", "no metadata"))
        return partes.joined(separator: " · ")
    }
}

public enum CatalogoDeReceitas {
    public static let memorias = Receita(
        id: "memorias",
        nome: ("Memórias", "Memórias"),
        resumo: ("Fotos até 2400 px, com as datas", "Photos up to 2,400 px, dates kept"),
        ajustes: AjustesDeImagem(formato: .jpeg, qualidade: 82, ladoMaximo: 2400, metadados: .manter),
        ambiente: .comprimir,
        sigla: "MEM"
    )

    public static let bsurda = Receita(
        id: "bsurda",
        nome: ("@bsurda", "@bsurda"),
        resumo: ("Imagens para o site, em WebP", "Images for the website, in WebP"),
        ajustes: AjustesDeImagem(formato: .webp, qualidade: 84, ladoMaximo: 1920, metadados: .remover),
        ambiente: .comprimir,
        sigla: "BS"
    )

    public static let heicParaJPEG = Receita(
        id: "heic-jpeg",
        nome: ("HEIC para JPEG", "HEIC to JPEG"),
        resumo: ("Fotos de convidados e clientes", "Photos from guests and clients"),
        ajustes: AjustesDeImagem(formato: .jpeg, qualidade: 90, ladoMaximo: nil, metadados: .manter, soHEIC: true),
        ambiente: .converter,
        sigla: "JPG"
    )

    /// Perfis de tela (docs/briefs/funcoes.md, frente 1). O foco é o codec: resolução e formato de
    /// quadro ficam como vieram do export.
    public static let telaoH264 = Receita(
        id: "telao-h264",
        nome: ("Telão em H.264", "LED wall in H.264"),
        resumo: ("Telões, TVs e projetores", "LED walls, TVs and projectors"),
        ajustes: .semReceita,
        video: AjustesDeVideo(codec: .h264, qualidade: 70),
        ambiente: .converter,
        sigla: "264"
    )

    public static let telaoMPEG4 = Receita(
        id: "telao-mpeg4",
        nome: ("Telão em MPEG-4", "LED wall in MPEG-4"),
        resumo: ("Players que só aceitam MPEG-4", "Players that only take MPEG-4"),
        ajustes: .semReceita,
        video: AjustesDeVideo(codec: .mpeg4, qualidade: 90),
        ambiente: .converter,
        sigla: "MP4"
    )

    public static let todas: [Receita] = [memorias, bsurda, heicParaJPEG, telaoH264, telaoMPEG4]

    /// Favoritas de quem nunca escolheu: as duas receitas de uso do Gui.
    public static let favoritasPadrao = [memorias.id, bsurda.id]

    /// As receitas que moram num ambiente. A Bancada vê todas.
    public static func doAmbiente(_ ambiente: Ambiente) -> [Receita] {
        ambiente == .bancada ? todas : todas.filter { $0.ambiente == ambiente || ($0.ajustes.soHEIC && ambiente == .comprimir) }
    }

    public static func receita(id: String?) -> Receita? {
        guard let id else { return nil }
        return todas.first { $0.id == id }
    }
}
