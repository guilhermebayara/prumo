// Formatos de imagem que o Prumo reconhece, e os tipos de arquivo que chegam à bancada.

public enum FormatoDeImagem: String, CaseIterable, Sendable, Codable, Hashable {
    case jpeg, heic, png, webp, tiff, gif, avif, outro

    /// A partir do identificador de tipo que o ImageIO informa (UTI).
    public init(identificadorDeTipo: String) {
        switch identificadorDeTipo.lowercased() {
        case "public.jpeg": self = .jpeg
        case "public.heic", "public.heif", "public.heics": self = .heic
        case "public.png": self = .png
        case "org.webmproject.webp": self = .webp
        case "public.tiff": self = .tiff
        case "com.compuserve.gif": self = .gif
        case "public.avif": self = .avif
        default: self = .outro
        }
    }

    /// Identificador de tipo para gravar no formato.
    public var identificadorDeTipo: String {
        switch self {
        case .jpeg: "public.jpeg"
        case .heic: "public.heic"
        case .png: "public.png"
        case .webp: "org.webmproject.webp"
        case .tiff: "public.tiff"
        case .gif: "com.compuserve.gif"
        case .avif: "public.avif"
        case .outro: "public.image"
        }
    }

    /// Extensão do arquivo gravado neste formato.
    public var extensao: String {
        switch self {
        case .jpeg: "jpg"
        case .heic: "heic"
        case .png: "png"
        case .webp: "webp"
        case .tiff: "tiff"
        case .gif: "gif"
        case .avif: "avif"
        case .outro: "img"
        }
    }

    /// Extensões que contam como o mesmo formato, para manter a do original quando o formato não muda.
    public var extensoesEquivalentes: Set<String> {
        switch self {
        case .jpeg: ["jpg", "jpeg", "jpe"]
        case .heic: ["heic", "heif", "hif"]
        case .tiff: ["tif", "tiff"]
        default: [extensao]
        }
    }

    /// Nome curto, igual nos dois idiomas.
    public var nome: String {
        switch self {
        case .jpeg: "JPEG"
        case .heic: "HEIC"
        case .png: "PNG"
        case .webp: "WebP"
        case .tiff: "TIFF"
        case .gif: "GIF"
        case .avif: "AVIF"
        case .outro: "?"
        }
    }

    /// Formato com perda: a qualidade vale para ele.
    public var comPerda: Bool {
        switch self {
        case .jpeg, .heic, .webp, .avif: true
        default: false
        }
    }

    /// Formatos que uma receita pode escolher como saída.
    public static let saidas: [FormatoDeImagem] = [.jpeg, .heic, .png, .webp]
}

/// O que chega à bancada, pela extensão. Nesta primeira fatia o Prumo só trata imagem; vídeo e
/// compactado aparecem no raio-x como "fica para depois", sem sumir em silêncio.
public enum TipoDeArquivo: String, Sendable, Hashable, CaseIterable {
    case imagem, video, compactado, outro

    public static func de(extensao: String) -> TipoDeArquivo {
        let e = extensao.lowercased()
        if ["jpg", "jpeg", "jpe", "png", "heic", "heif", "hif", "webp", "tif", "tiff", "gif", "avif", "bmp", "dng"].contains(e) {
            return .imagem
        }
        if ["mov", "mp4", "m4v", "mkv", "avi", "webm", "mts", "m2ts", "3gp"].contains(e) { return .video }
        if ["zip", "rar", "7z", "tar", "gz", "tgz", "bz2", "xz"].contains(e) { return .compactado }
        return .outro
    }

    /// Nome do arquivo escondido do Mac, que nunca entra na bancada.
    public static func ehOcultoDoMac(_ nome: String) -> Bool {
        nome.hasPrefix(".") || nome == "Icon\r"
    }
}
