// A ficha técnica de uma imagem, o que o raio-x precisa saber dela. Quem lê o arquivo é o Motor
// (ImageIO); aqui fica só o dado e o texto em mono, igual ao Review.

/// Versão da entrada no volume quando o ImageIO leu a ficha.
public struct VersaoDoArquivo: Sendable, Hashable, Codable {
    public let volume: Int32
    public let inode: UInt64
    public let bytes: Int64
    public let segundos: Int
    public let nanos: Int
    public let alteracao: Int
    public let nanosAlteracao: Int

    public init(volume: Int32, inode: UInt64, bytes: Int64, segundos: Int, nanos: Int,
                alteracao: Int, nanosAlteracao: Int) {
        self.volume = volume
        self.inode = inode
        self.bytes = bytes
        self.segundos = segundos
        self.nanos = nanos
        self.alteracao = alteracao
        self.nanosAlteracao = nanosAlteracao
    }
}

public struct FichaDeImagem: Sendable, Hashable, Codable {
    public var versao: VersaoDoArquivo?
    public var formato: FormatoDeImagem
    public var largura: Int
    public var altura: Int
    public var bytes: Int64
    /// EXIF, IPTC ou GPS presentes.
    public var temMetadados: Bool
    public var temGPS: Bool
    /// Bits por componente, quando o arquivo diz.
    public var profundidade: Int?
    /// Nome do perfil de cor, como "Display P3".
    public var perfilDeCor: String?
    /// Orientação EXIF diferente de 1: a foto está girada só em metadado.
    public var giradaEmMetadado: Bool

    public init(formato: FormatoDeImagem, largura: Int, altura: Int, bytes: Int64,
                temMetadados: Bool = false, temGPS: Bool = false, profundidade: Int? = nil,
                perfilDeCor: String? = nil, giradaEmMetadado: Bool = false) {
        self.formato = formato
        self.largura = largura
        self.altura = altura
        self.bytes = bytes
        self.temMetadados = temMetadados
        self.temGPS = temGPS
        self.profundidade = profundidade
        self.perfilDeCor = perfilDeCor
        self.giradaEmMetadado = giradaEmMetadado
    }

    public var maiorLado: Int { max(largura, altura) }

    /// "HEIC · 4032 × 3024 · Display P3 · GPS"
    public func texto(_ idioma: Idioma) -> String {
        var partes = [formato.nome, "\(largura) × \(altura)"]
        if let profundidade, profundidade > 8 { partes.append(idioma.texto("\(profundidade) bits", "\(profundidade)-bit")) }
        if let perfilDeCor, !perfilDeCor.isEmpty { partes.append(perfilDeCor) }
        if temGPS { partes.append("GPS") }
        return partes.joined(separator: " · ")
    }
}
