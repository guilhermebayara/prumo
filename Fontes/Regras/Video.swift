import Foundation

// Vídeo: a ficha que o ffprobe devolve, os ajustes dos perfis de tela e o raio-x de vídeo
// (docs/briefs/funcoes.md, frentes 1 e 2). Nos telões o foco é o codec: resolução e formato de
// quadro continuam vindo do export do arquivo, e o Prumo não mexe neles.

/// Codec de vídeo de saída de um perfil de tela.
public enum CodecDeVideo: String, CaseIterable, Sendable, Codable, Hashable {
    /// H.264 pelo codificador de hardware do Mac.
    case h264
    /// MPEG-4 Part 2, para os aparelhos que só aceitam ele.
    case mpeg4

    /// Nome do codec no ffprobe.
    public var nomeNoFFprobe: String {
        switch self {
        case .h264: "h264"
        case .mpeg4: "mpeg4"
        }
    }

    /// Nome curto, igual nos dois idiomas.
    public var nome: String {
        switch self {
        case .h264: "H.264"
        case .mpeg4: "MPEG-4"
        }
    }
}

/// Nome curto de um codec lido pelo ffprobe, para a tela.
public enum NomeDeCodec {
    public static func video(_ codec: String) -> String {
        switch codec {
        case "h264": "H.264"
        case "hevc": "HEVC"
        case "mpeg4": "MPEG-4"
        case "prores": "ProRes"
        case "av1": "AV1"
        case "vp9": "VP9"
        case "mjpeg": "MJPEG"
        default: codec.uppercased()
        }
    }

    public static func audio(_ codec: String) -> String {
        switch codec {
        case "aac": "AAC"
        case "mp3": "MP3"
        case "ac3": "AC-3"
        case "eac3": "E-AC-3"
        case "opus": "Opus"
        case "flac": "FLAC"
        case "alac": "ALAC"
        default: codec.hasPrefix("pcm_") ? "PCM" : codec.uppercased()
        }
    }
}

public struct FichaDeVideo: Sendable, Hashable, Codable {
    /// O arquivo lido, como na imagem: a troca com o original só acontece se ele ainda for este.
    public var versao: VersaoDoArquivo?
    public var codec: String
    public var largura: Int
    public var altura: Int
    /// Bits por componente (8, 10, 12).
    public var bits: Int
    /// PQ ou HLG.
    public var hdr: Bool
    /// Quadros por segundo médios.
    public var quadrosPorSegundo: Double
    /// A taxa nominal e a média não batem: o iPhone grava assim com pouca luz.
    public var quadrosVariaveis: Bool
    /// Rotação só em metadado, em graus (90, 180, 270). Zero quando o vídeo já está de pé.
    public var rotacao: Int
    public var audio: String?
    public var taxaDeAudio: Int?
    public var duracao: Double
    /// Duração de cada faixa, quando o recipiente informa. A conferência compara faixa com faixa:
    /// a duração do arquivo pode vir só da faixa mais longa.
    public var duracaoDoVideo: Double?
    public var duracaoDoAudio: Double?
    public var bytes: Int64

    public init(codec: String, largura: Int, altura: Int, bits: Int = 8, hdr: Bool = false,
                quadrosPorSegundo: Double = 30, quadrosVariaveis: Bool = false, rotacao: Int = 0,
                audio: String? = "aac", taxaDeAudio: Int? = 48000, duracao: Double,
                duracaoDoVideo: Double? = nil, duracaoDoAudio: Double? = nil, bytes: Int64) {
        self.codec = codec
        self.largura = largura
        self.altura = altura
        self.bits = bits
        self.hdr = hdr
        self.quadrosPorSegundo = quadrosPorSegundo
        self.quadrosVariaveis = quadrosVariaveis
        self.rotacao = rotacao
        self.audio = audio
        self.taxaDeAudio = taxaDeAudio
        self.duracao = duracao
        self.duracaoDoVideo = duracaoDoVideo
        self.duracaoDoAudio = duracaoDoAudio
        self.bytes = bytes
    }

    /// "HEVC · 1920 × 1080 · 10 bits · HDR · 0:42"
    public func texto(_ idioma: Idioma) -> String {
        var partes = [NomeDeCodec.video(codec), "\(largura) × \(altura)"]
        if bits > 8 { partes.append(idioma.texto("\(bits) bits", "\(bits)-bit")) }
        if hdr { partes.append("HDR") }
        partes.append(Numeros.duracao(duracao))
        return partes.joined(separator: " · ")
    }

    /// Lê a saída do `ffprobe -print_format json -show_format -show_streams`.
    public static func doFFprobe(_ json: Data, bytes: Int64) -> FichaDeVideo? {
        guard let raiz = try? JSONSerialization.jsonObject(with: json) as? [String: Any],
              let fluxos = raiz["streams"] as? [[String: Any]] else { return nil }
        // Capa embutida (attached_pic) não conta como vídeo.
        guard let video = fluxos.first(where: { fluxo in
            fluxo["codec_type"] as? String == "video"
                && ((fluxo["disposition"] as? [String: Any])?["attached_pic"] as? Int ?? 0) == 0
        }),
              let codec = video["codec_name"] as? String,
              let largura = video["width"] as? Int, let altura = video["height"] as? Int,
              largura > 0, altura > 0
        else { return nil }
        let audio = fluxos.first { $0["codec_type"] as? String == "audio" }
        let formato = raiz["format"] as? [String: Any] ?? [:]

        let pixel = video["pix_fmt"] as? String ?? ""
        let bitsCrus = Int(video["bits_per_raw_sample"] as? String ?? "") ?? 0
        let bits = max(bitsCrus, pixel.contains("p010") || pixel.contains("10le") || pixel.contains("10be") ? 10
                       : pixel.contains("12le") || pixel.contains("12be") ? 12 : 8)
        let transferencia = video["color_transfer"] as? String ?? ""

        let nominal = fracao(video["r_frame_rate"] as? String)
        let media = fracao(video["avg_frame_rate"] as? String)
        let fps = media > 0 ? media : nominal
        let variaveis = nominal > 0 && media > 0 && abs(nominal - media) / nominal > 0.01

        let duracao = Double(formato["duration"] as? String ?? "") ?? Double(video["duration"] as? String ?? "") ?? 0

        return FichaDeVideo(
            codec: codec,
            largura: largura,
            altura: altura,
            bits: bits,
            hdr: ["smpte2084", "arib-std-b67"].contains(transferencia),
            quadrosPorSegundo: fps,
            quadrosVariaveis: variaveis,
            rotacao: rotacao(video),
            audio: audio?["codec_name"] as? String,
            taxaDeAudio: Int(audio?["sample_rate"] as? String ?? ""),
            duracao: duracao,
            duracaoDoVideo: duracaoDaFaixa(video),
            duracaoDoAudio: audio.flatMap(duracaoDaFaixa),
            bytes: bytes
        )
    }

    /// Duração de uma faixa: o campo "duration" (MP4, MOV) ou a etiqueta DURATION (Matroska).
    static func duracaoDaFaixa(_ fluxo: [String: Any]) -> Double? {
        if let texto = fluxo["duration"] as? String, let valor = Double(texto) { return valor }
        let etiquetas = fluxo["tags"] as? [String: Any] ?? [:]
        guard let texto = (etiquetas["DURATION"] ?? etiquetas["duration"]) as? String else { return nil }
        // "00:00:10.000000000"
        let partes = texto.split(separator: ":").compactMap { Double($0) }
        guard partes.count == 3 else { return nil }
        return partes[0] * 3600 + partes[1] * 60 + partes[2]
    }

    /// A saída cobre a mesma duração do original em cada faixa. Folga de três quadros (no mínimo
    /// 0,15 s), fixa, para não crescer com o tamanho do vídeo.
    public func cobre(_ original: FichaDeVideo) -> Bool {
        let quadro = 1 / max(original.quadrosPorSegundo, 1)
        let folga = max(0.15, 3 * quadro)
        func perto(_ a: Double?, _ b: Double?) -> Bool {
            guard let b else { return true }
            guard let a else { return false }
            return abs(a - b) <= folga
        }
        let videoOriginal = original.duracaoDoVideo ?? original.duracao
        guard perto(duracaoDoVideo ?? duracao, videoOriginal) else { return false }
        if original.audio != nil {
            guard audio != nil, perto(duracaoDoAudio ?? duracao, original.duracaoDoAudio ?? original.duracao) else { return false }
        }
        return abs(duracao - original.duracao) <= folga
    }

    /// "30000/1001" em número.
    static func fracao(_ texto: String?) -> Double {
        guard let texto else { return 0 }
        let partes = texto.split(separator: "/").compactMap { Double($0) }
        guard partes.count == 2, partes[1] > 0 else { return partes.first ?? 0 }
        return partes[0] / partes[1]
    }

    /// Rotação pela matriz de exibição (ffmpeg novo) ou pela etiqueta "rotate" (antigo), em 0, 90,
    /// 180 ou 270.
    static func rotacao(_ video: [String: Any]) -> Int {
        var graus: Double = 0
        if let lados = video["side_data_list"] as? [[String: Any]],
           let matriz = lados.first(where: { $0["side_data_type"] as? String == "Display Matrix" }),
           let valor = matriz["rotation"] {
            graus = (valor as? Double) ?? Double(valor as? Int ?? 0)
        } else if let etiquetas = video["tags"] as? [String: Any], let texto = etiquetas["rotate"] as? String {
            graus = Double(texto) ?? 0
        }
        let normal = (Int(graus.rounded()) % 360 + 360) % 360
        return normal
    }
}

public struct AjustesDeVideo: Sendable, Codable, Hashable {
    public var codec: CodecDeVideo
    /// De 50 a 100.
    public var qualidade: Int

    public init(codec: CodecDeVideo, qualidade: Int) {
        self.codec = codec
        self.qualidade = min(max(qualidade, 50), 100)
    }

    /// Recipiente de saída: os players de telão e as TVs leem MP4.
    public static let extensao = "mp4"
}

// MARK: - Comando do ffmpeg

/// Os argumentos do ffmpeg para um arquivo. Nada aqui roda: o Motor chama o ffmpeg com eles, e o
/// editor de receita mostra o comando recolhido (docs/briefs/telas.md).
public enum ComandoDeVideo {
    /// Só troca o recipiente, sem recodificar: o único motivo é a extensão.
    public static func soRecipiente(_ motivos: [Motivo]) -> Bool {
        !motivos.isEmpty && motivos.allSatisfy { if case .recipiente = $0 { true } else { false } }
    }

    /// Taxa de quadros constante mais próxima da média, entre as de vídeo comuns.
    public static func quadrosConstantes(_ media: Double) -> String {
        let comuns: [(Double, String)] = [
            (23.976, "24000/1001"), (24, "24"), (25, "25"), (29.97, "30000/1001"), (30, "30"),
            (50, "50"), (59.94, "60000/1001"), (60, "60"),
        ]
        guard media > 0 else { return "30" }
        return comuns.min { abs($0.0 - media) < abs($1.0 - media) }!.1
    }

    /// q do codificador MPEG-4 do ffmpeg (1 é o melhor) a partir da qualidade de 50 a 100.
    public static func qDoMPEG4(_ qualidade: Int) -> Int {
        min(max((100 - qualidade) / 10 + 1, 1), 31)
    }

    public static func argumentos(entrada: String, saida: String, ficha: FichaDeVideo,
                                  ajustes: AjustesDeVideo, motivos: [Motivo]) -> [String] {
        var a = ["-nostdin", "-hide_banner", "-v", "error", "-nostats", "-progress", "pipe:1"]

        if soRecipiente(motivos) {
            a += ["-i", entrada, "-map", "0:v:0", "-map", "0:a:0?", "-c", "copy",
                  "-map_metadata", "0", "-movflags", "+faststart", "-n", saida]
            return a
        }

        // HDR ou 10 bits: a conversão de cor para SDR bt709 sai pelo VideoToolbox (scale_vt), que
        // faz o mapeamento de tom sem precisar do zimg. A decodificação fica em software para a
        // rotação ser aplicada antes (o ffmpeg gira sozinho, mas só quadro em software), e o quadro
        // sobe para o VideoToolbox depois. Com quadro de hardware na saída, nada de -pix_fmt nem
        // -color_*: o ffmpeg tentaria converter em software e falharia. O scale_vt já marca a cor.
        let converteCor = ficha.hdr || ficha.bits > 8
        if converteCor {
            a += ["-init_hw_device", "videotoolbox=vt", "-filter_hw_device", "vt"]
        }
        a += ["-i", entrada, "-map", "0:v:0", "-map", "0:a:0?", "-map_metadata", "0", "-sn", "-dn"]

        let bt709 = "setparams=range=tv:color_primaries=bt709:color_trc=bt709:colorspace=bt709"
        var filtros: [String] = []
        if converteCor {
            filtros += ["format=p010le", "hwupload",
                        "scale_vt=color_matrix=bt709:color_primaries=bt709:color_transfer=bt709"]
            if ajustes.codec == .mpeg4 {
                // O MPEG-4 do ffmpeg só lê quadro em software. Depois do hwdownload o quadro ainda
                // vem marcado como bt2020, com os pixels já em bt709: o setparams corrige a marca.
                filtros += ["hwdownload", "format=p010le", bt709, "format=yuv420p"]
            }
        } else {
            filtros += ["format=yuv420p"]
        }
        a += ["-vf", filtros.joined(separator: ",")]
        a += ["-fps_mode", "cfr", "-r", quadrosConstantes(ficha.quadrosPorSegundo)]

        switch ajustes.codec {
        case .h264:
            a += ["-c:v", "h264_videotoolbox", "-q:v", "\(ajustes.qualidade)", "-profile:v", "high", "-tag:v", "avc1"]
        case .mpeg4:
            a += ["-c:v", "mpeg4", "-q:v", "\(qDoMPEG4(ajustes.qualidade))", "-tag:v", "mp4v"]
        }
        if !converteCor {
            a += ["-color_primaries", "bt709", "-color_trc", "bt709", "-colorspace", "bt709"]
        }

        if let audio = ficha.audio {
            if audio == "aac" && ficha.taxaDeAudio == 48000 {
                a += ["-c:a", "copy"]
            } else {
                a += ["-c:a", "aac", "-b:a", "192k", "-ar", "48000"]
            }
        }
        a += ["-movflags", "+faststart", "-n", saida]
        return a
    }
}
