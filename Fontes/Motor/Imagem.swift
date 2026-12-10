import Foundation
import ImageIO
import Regras
import UniformTypeIdentifiers

// Leitura e codificação de imagem pelo ImageIO do Mac. Nada aqui grava no disco: quem grava e
// cuida dos originais é a Gravacao.

public enum Imagem {
    /// Formatos que este Mac consegue gravar, perguntado ao ImageIO uma vez.
    public static let gravaveis: Set<FormatoDeImagem> = {
        let tipos = (CGImageDestinationCopyTypeIdentifiers() as? [String]) ?? []
        return Set(tipos.map(FormatoDeImagem.init(identificadorDeTipo:)).filter { $0 != .outro })
    }()

    /// Lê a ficha técnica sem decodificar a imagem inteira.
    public static func ficha(de url: URL) throws(ErroDoPrumo) -> FichaDeImagem {
        guard Entrada.arquivoRegular(url), let versao = VersaoDoArquivo(url) else { throw .naoAbriu }
        guard let fonte = CGImageSourceCreateWithURL(url as CFURL, [kCGImageSourceShouldCache: false] as CFDictionary),
              CGImageSourceGetCount(fonte) > 0,
              let tipo = CGImageSourceGetType(fonte) as String?,
              let props = CGImageSourceCopyPropertiesAtIndex(fonte, 0, nil) as? [CFString: Any],
              let largura = props[kCGImagePropertyPixelWidth] as? Int,
              let altura = props[kCGImagePropertyPixelHeight] as? Int,
              largura > 0, altura > 0
        else { throw .naoAbriu }

        let xmp = CGImageSourceCopyMetadataAtIndex(fonte, 0, nil)
        // GPS pode vir só no XMP (um PNG exportado por outro app, por exemplo).
        let gps = props[kCGImagePropertyGPSDictionary] != nil
            || xmp.flatMap { CGImageMetadataCopyTagMatchingImageProperty($0, kCGImagePropertyGPSDictionary, kCGImagePropertyGPSLatitude) } != nil
        let exif = props[kCGImagePropertyExifDictionary] != nil
        let iptc = props[kCGImagePropertyIPTCDictionary] != nil || xmpAlemDoTecnico(xmp)
        let orientacao = props[kCGImagePropertyOrientation] as? Int ?? 1

        guard VersaoDoArquivo(url) == versao else { throw .originalMudou }
        var ficha = FichaDeImagem(
            formato: FormatoDeImagem(identificadorDeTipo: tipo),
            largura: largura,
            altura: altura,
            bytes: versao.bytes,
            temMetadados: gps || exif || iptc,
            temGPS: gps,
            profundidade: props[kCGImagePropertyDepth] as? Int,
            perfilDeCor: props[kCGImagePropertyProfileName] as? String,
            giradaEmMetadado: orientacao != 1
        )
        ficha.versao = versao
        return ficha
    }

    /// Campos que só descrevem os pixels e não dizem nada de quem, onde ou com quê.
    static let camposTecnicos: Set<String> = [
        "Orientation", "XResolution", "YResolution", "ResolutionUnit",
        "PixelXDimension", "PixelYDimension", "ColorSpace",
    ]

    /// Diz se o XMP traz algum campo além dos técnicos.
    static func xmpAlemDoTecnico(_ xmp: CGImageMetadata?) -> Bool {
        guard let xmp, let tags = CGImageMetadataCopyTags(xmp) as? [CGImageMetadataTag] else { return false }
        return tags.contains { tag in
            let nome = CGImageMetadataTagCopyName(tag) as String? ?? ""
            return !camposTecnicos.contains(nome)
        }
    }

    /// Codifica a imagem com os ajustes e devolve os bytes do arquivo de saída. A orientação em
    /// metadado é aplicada nos pixels, então a saída sai de pé com orientação 1.
    public static func codificar(_ url: URL, ficha: FichaDeImagem, ajustes: AjustesDeImagem,
                                 gravaveis: Set<FormatoDeImagem> = Imagem.gravaveis) throws(ErroDoPrumo) -> Data {
        let formato = ajustes.formatoDeSaida(para: ficha.formato)
        guard gravaveis.contains(formato) else { throw .semSuporte(formato) }
        guard let fonte = CGImageSourceCreateWithURL(url as CFURL, [kCGImageSourceShouldCache: false] as CFDictionary)
        else { throw .naoAbriu }

        let alvo = min(ficha.maiorLado, ajustes.ladoMaximo ?? ficha.maiorLado)
        let opcoes: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceThumbnailMaxPixelSize: alvo,
            kCGImageSourceShouldCacheImmediately: true,
        ]
        guard let imagem = CGImageSourceCreateThumbnailAtIndex(fonte, 0, opcoes as CFDictionary) else { throw .naoAbriu }

        var propriedades: [CFString: Any] = [kCGImagePropertyOrientation: 1]
        if formato.comPerda {
            propriedades[kCGImageDestinationLossyCompressionQuality] = Double(ajustes.qualidade) / 100
        }
        if ajustes.metadados == .manter,
           let originais = CGImageSourceCopyPropertiesAtIndex(fonte, 0, nil) as? [CFString: Any] {
            for chave in [kCGImagePropertyExifDictionary, kCGImagePropertyExifAuxDictionary, kCGImagePropertyGPSDictionary,
                          kCGImagePropertyIPTCDictionary, kCGImagePropertyTIFFDictionary] {
                if let valor = originais[chave] { propriedades[chave] = valor }
            }
            if var tiff = propriedades[kCGImagePropertyTIFFDictionary] as? [CFString: Any] {
                tiff[kCGImagePropertyTIFFOrientation] = 1
                propriedades[kCGImagePropertyTIFFDictionary] = tiff
            }
            if var exif = propriedades[kCGImagePropertyExifDictionary] as? [CFString: Any] {
                exif[kCGImagePropertyExifPixelXDimension] = imagem.width
                exif[kCGImagePropertyExifPixelYDimension] = imagem.height
                propriedades[kCGImagePropertyExifDictionary] = exif
            }
        }

        let dados = NSMutableData()
        guard let destino = CGImageDestinationCreateWithData(dados, formato.identificadorDeTipo as CFString, 1, nil)
        else { throw .semSuporte(formato) }
        CGImageDestinationAddImage(destino, imagem, propriedades as CFDictionary)
        guard CGImageDestinationFinalize(destino), dados.length > 0 else { throw .naoGravou }
        return dados as Data
    }

    /// Miniatura para a tela, de pé, com o maior lado em `lado` pixels.
    public static func miniatura(_ url: URL, lado: Int) -> CGImage? {
        guard let fonte = CGImageSourceCreateWithURL(url as CFURL, nil) else { return nil }
        return miniatura(fonte, lado: lado)
    }

    /// Miniatura a partir dos bytes de uma saída ainda não gravada (antes e depois do avulso).
    public static func miniatura(_ dados: Data, lado: Int) -> CGImage? {
        guard let fonte = CGImageSourceCreateWithData(dados as CFData, nil) else { return nil }
        return miniatura(fonte, lado: lado)
    }

    private static func miniatura(_ fonte: CGImageSource, lado: Int) -> CGImage? {
        CGImageSourceCreateThumbnailAtIndex(fonte, 0, [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceThumbnailMaxPixelSize: lado,
        ] as CFDictionary)
    }

    /// Confere uma saída gravada: o disco guardou exatamente os bytes codificados, eles abrem
    /// como imagem completa no formato esperado, e o maior lado não passa do limite.
    static func conferir(_ url: URL, dados: Data, formato: FormatoDeImagem, maiorLado: Int) -> Bool {
        guard let gravado = try? Data(contentsOf: url, options: .uncached), gravado == dados else { return false }
        return conferir(dados: gravado, formato: formato, maiorLado: maiorLado)
    }

    /// A parte da conferência que olha só os bytes: decodifica a imagem inteira.
    static func conferir(dados: Data, formato: FormatoDeImagem, maiorLado: Int) -> Bool {
        guard let fonte = CGImageSourceCreateWithData(dados as CFData, [kCGImageSourceShouldCache: false] as CFDictionary),
              CGImageSourceGetStatus(fonte) == .statusComplete,
              CGImageSourceGetStatusAtIndex(fonte, 0) == .statusComplete,
              let tipo = CGImageSourceGetType(fonte) as String?,
              FormatoDeImagem(identificadorDeTipo: tipo) == formato,
              let imagem = CGImageSourceCreateImageAtIndex(fonte, 0, [kCGImageSourceShouldCacheImmediately: true] as CFDictionary)
        else { return false }
        // O ImageIO pode arredondar o lado reduzido para baixo em um pixel, nunca para cima.
        let lado = max(imagem.width, imagem.height)
        return lado <= maiorLado && lado >= maiorLado - 1
    }
}
