// O raio-x: lê a ficha de cada arquivo contra os ajustes do lote e diz se está no prumo e, se não
// está, por quê. Só converte o que precisa; o resto segue intacto (docs/briefs/funcoes.md, frente 2).
// Na tela, os arquivos vêm agrupados por motivo (docs/briefs/telas.md).

public enum Motivo: Sendable, Hashable {
    /// Chegou em HEIC e a receita pede outro formato.
    case heic(para: FormatoDeImagem)
    /// Formato diferente do que a receita pede.
    case formato(de: FormatoDeImagem, para: FormatoDeImagem)
    /// Maior lado acima do limite da receita.
    case grande(lado: Int, limite: Int)
    /// Tem metadados e a receita pede para tirar.
    case metadados(gps: Bool)

    // Vídeo, pelo perfil de tela (docs/briefs/funcoes.md, frente 1).
    /// Codec diferente do que o perfil pede (HEVC do iPhone, ProRes...).
    case codecDeVideo(de: String, para: CodecDeVideo)
    /// PQ ou HLG: o telão mostra lavado ou escuro.
    case hdr
    /// 10 ou 12 bits, sem HDR.
    case bits(Int)
    /// Taxa de quadros variável.
    case quadrosVariaveis
    /// De pé só em metadado: muito player ignora e mostra deitado.
    case girado(Int)
    /// Áudio fora de AAC 48 kHz.
    case audio(codec: String, taxa: Int?)
    /// Tudo certo por dentro, mas a extensão não é MP4: só troca o recipiente, sem recodificar.
    case recipiente(String)

    public var grupo: GrupoDoRaioX {
        switch self {
        case .heic: .heic
        case .formato: .formato
        case .grande: .tamanho
        case .metadados: .metadados
        case .codecDeVideo: .codec
        case .hdr, .bits: .cor
        case .quadrosVariaveis: .quadros
        case .girado: .rotacao
        case .audio: .audio
        case .recipiente: .recipiente
        }
    }
}

/// Os grupos do raio-x, na ordem da tela.
public enum GrupoDoRaioX: String, Sendable, Hashable, CaseIterable, Identifiable {
    case heic, formato, tamanho, metadados
    case codec, cor, quadros, rotacao, audio, recipiente
    /// Imagem numa receita de vídeo, ou vídeo numa receita de imagem: fica como está.
    case outroTipo
    /// Precisa de algo que esta versão ainda não faz (vídeo, compactado) ou de um formato que o
    /// Mac não grava.
    case depois
    case ilegivel
    case noPrumo

    public var id: String { rawValue }

    /// Grupo que conta como "fora do prumo" e vai para a fila.
    public var converte: Bool {
        switch self {
        case .heic, .formato, .tamanho, .metadados, .codec, .cor, .quadros, .rotacao, .audio, .recipiente: true
        default: false
        }
    }
}

public enum Veredito: Sendable, Hashable {
    case noPrumo
    case fora([Motivo])
    case depois(TipoDeArquivo)
    case semSuporte(FormatoDeImagem)
    /// Arquivo de outro tipo que a receita (imagem ou vídeo).
    case outroTipo(TipoDeArquivo)
    case ilegivel

    public var grupo: GrupoDoRaioX {
        switch self {
        case .noPrumo: .noPrumo
        case .fora(let motivos): motivos.first?.grupo ?? .noPrumo
        case .outroTipo: .outroTipo
        case .depois, .semSuporte: .depois
        case .ilegivel: .ilegivel
        }
    }

    public var motivos: [Motivo] {
        if case .fora(let m) = self { return m }
        return []
    }
}

public enum RaioX {
    /// Os motivos de um arquivo, na ordem de peso: formato primeiro, depois tamanho e metadados.
    /// `gravaveis` são os formatos que o Mac consegue gravar; sem o formato de saída entre eles, o
    /// arquivo fica para depois.
    public static func avaliar(_ ficha: FichaDeImagem, _ ajustes: AjustesDeImagem,
                               gravaveis: Set<FormatoDeImagem> = Set(FormatoDeImagem.saidas)) -> Veredito {
        if ficha.formato == .outro { return .ilegivel }
        if ajustes.soHEIC {
            guard ficha.formato == .heic else { return .noPrumo }
            let destino = ajustes.formato ?? .jpeg
            if destino == .heic { return .noPrumo }
            return gravaveis.contains(destino) ? .fora([.heic(para: destino)]) : .semSuporte(destino)
        }

        var motivos: [Motivo] = []
        let destino = ajustes.formatoDeSaida(para: ficha.formato)
        if destino != ficha.formato {
            motivos.append(ficha.formato == .heic ? .heic(para: destino) : .formato(de: ficha.formato, para: destino))
        }
        if let limite = ajustes.ladoMaximo, ficha.maiorLado > limite {
            motivos.append(.grande(lado: ficha.maiorLado, limite: limite))
        }
        if ajustes.metadados == .remover && (ficha.temMetadados || ficha.temGPS) {
            motivos.append(.metadados(gps: ficha.temGPS))
        }
        if motivos.isEmpty { return .noPrumo }
        return gravaveis.contains(destino) ? .fora(motivos) : .semSuporte(destino)
    }

    /// Veredito de um arquivo que não é imagem.
    public static func avaliar(tipo: TipoDeArquivo) -> Veredito {
        tipo == .imagem ? .ilegivel : .depois(tipo)
    }

    /// Os motivos de um vídeo contra o perfil de tela, na ordem de peso. `extensao` é a do arquivo.
    public static func avaliar(_ ficha: FichaDeVideo, _ ajustes: AjustesDeVideo, extensao: String) -> Veredito {
        var motivos: [Motivo] = []
        if ficha.codec != ajustes.codec.nomeNoFFprobe {
            motivos.append(.codecDeVideo(de: ficha.codec, para: ajustes.codec))
        }
        if ficha.hdr {
            motivos.append(.hdr)
        } else if ficha.bits > 8 {
            motivos.append(.bits(ficha.bits))
        }
        if ficha.quadrosVariaveis { motivos.append(.quadrosVariaveis) }
        if ficha.rotacao != 0 { motivos.append(.girado(ficha.rotacao)) }
        if let audio = ficha.audio, audio != "aac" || ficha.taxaDeAudio != 48000 {
            motivos.append(.audio(codec: audio, taxa: ficha.taxaDeAudio))
        }
        if extensao.lowercased() != AjustesDeVideo.extensao {
            motivos.append(.recipiente(extensao))
        }
        return motivos.isEmpty ? .noPrumo : .fora(motivos)
    }
}

// MARK: - Textos

public enum TextosDoRaioX {
    /// Título do grupo: "Fotos em HEIC".
    public static func titulo(_ grupo: GrupoDoRaioX, _ ajustes: AjustesDeImagem, _ idioma: Idioma) -> String {
        switch grupo {
        case .heic: idioma.texto("Fotos em HEIC", "Photos in HEIC")
        case .formato: idioma.texto("Em outro formato", "In another format")
        case .tamanho:
            if let lado = ajustes.ladoMaximo {
                idioma.texto("Maiores que \(Numeros.inteiro(lado, idioma)) px", "Larger than \(Numeros.inteiro(lado, idioma)) px")
            } else {
                idioma.texto("Grandes demais", "Too large")
            }
        case .metadados: idioma.texto("Com metadados", "With metadata")
        case .codec: idioma.texto("Em outro codec", "In another codec")
        case .cor: idioma.texto("HDR ou 10 bits", "HDR or 10-bit")
        case .quadros: idioma.texto("Com quadros variáveis", "With variable frame rate")
        case .rotacao: idioma.texto("Girados só no metadado", "Rotated only in metadata")
        case .audio: idioma.texto("Áudio fora do padrão", "Audio off standard")
        case .recipiente: idioma.texto("Fora de MP4", "Not in MP4")
        case .outroTipo: idioma.texto("De outro tipo", "Another kind")
        case .depois: idioma.texto("Fica para depois", "Not yet")
        case .ilegivel: idioma.texto("Não consigo ler", "Can't read")
        case .noPrumo: idioma.texto("No prumo", "In plumb")
        }
    }

    /// O que acontece com o grupo: "viram JPEG".
    public static func destino(_ grupo: GrupoDoRaioX, _ ajustes: AjustesDeImagem, video: AjustesDeVideo? = nil,
                               _ idioma: Idioma) -> String {
        let codec = video?.codec.nome ?? "H.264"
        switch grupo {
        case .heic:
            let nome = (ajustes.formato ?? .jpeg).nome
            return idioma.texto("viram \(nome)", "become \(nome)")
        case .formato:
            let nome = ajustes.formato?.nome ?? "?"
            return idioma.texto("viram \(nome)", "become \(nome)")
        case .tamanho:
            let lado = Numeros.inteiro(ajustes.ladoMaximo ?? 0, idioma)
            return idioma.texto("diminuem para \(lado) px", "shrink to \(lado) px")
        case .metadados:
            return idioma.texto("saem sem localização e câmera", "lose location and camera data")
        case .codec:
            return idioma.texto("viram \(codec)", "become \(codec)")
        case .cor:
            return idioma.texto("viram SDR de 8 bits, com a cor convertida", "become 8-bit SDR, with color converted")
        case .quadros:
            return idioma.texto("passam a ter quadros constantes", "get a constant frame rate")
        case .rotacao:
            return idioma.texto("saem de pé de verdade", "come out truly upright")
        case .audio:
            return idioma.texto("áudio vira AAC 48 kHz", "audio becomes AAC 48 kHz")
        case .recipiente:
            return idioma.texto("só trocam para MP4, sem recodificar", "only move to MP4, no re-encoding")
        case .outroTipo:
            return video == nil
                ? idioma.texto("vídeos pedem uma receita de vídeo", "videos need a video recipe")
                : idioma.texto("imagens pedem uma receita de imagem", "images need an image recipe")
        case .depois:
            return idioma.texto("compactado e o que o Prumo não trata ficam de fora", "archives and what Prumo doesn't handle are left out")
        case .ilegivel:
            return idioma.texto("ficam de fora, sem mudança", "left out, unchanged")
        case .noPrumo:
            return idioma.texto("seguem intactos", "stay untouched")
        }
    }

    /// Motivo de um arquivo, curto, ao lado do nome.
    public static func motivo(_ motivo: Motivo, _ idioma: Idioma) -> String {
        switch motivo {
        case .heic(let para): return idioma.texto("HEIC para \(para.nome)", "HEIC to \(para.nome)")
        case .formato(let de, let para): return idioma.texto("\(de.nome) para \(para.nome)", "\(de.nome) to \(para.nome)")
        case .grande(let lado, let limite):
            return "\(Numeros.inteiro(lado, idioma)) → \(Numeros.inteiro(limite, idioma)) px"
        case .metadados(let gps):
            return gps ? idioma.texto("tem localização", "has location") : idioma.texto("tem metadados", "has metadata")
        case .codecDeVideo(let de, let para): return idioma.texto("\(NomeDeCodec.video(de)) para \(para.nome)", "\(NomeDeCodec.video(de)) to \(para.nome)")
        case .hdr: return "HDR"
        case .bits(let bits): return idioma.texto("\(bits) bits", "\(bits)-bit")
        case .quadrosVariaveis: return idioma.texto("quadros variáveis", "variable frame rate")
        case .girado(let graus): return idioma.texto("girado \(graus)°", "rotated \(graus)°")
        case .audio(let codec, let taxa):
            let khz = taxa.map { " " + Numeros.decimal(Double($0) / 1000, idioma) + " kHz" } ?? ""
            return NomeDeCodec.audio(codec) + khz
        case .recipiente(let extensao): return idioma.texto("\(extensao.uppercased()) para MP4", "\(extensao.uppercased()) to MP4")
        }
    }

    /// Motivo de um arquivo que fica de fora.
    public static func foraDoLote(_ veredito: Veredito, _ idioma: Idioma) -> String? {
        switch veredito {
        case .depois(.video): idioma.texto("vídeo, sem o ffmpeg no app", "video, ffmpeg missing from the app")
        case .outroTipo(.video): idioma.texto("vídeo, fora desta receita", "video, outside this recipe")
        case .outroTipo: idioma.texto("imagem, fora desta receita", "image, outside this recipe")
        case .depois(.compactado): idioma.texto("compactado, numa próxima versão", "archive, in a later version")
        case .depois: idioma.texto("tipo que o Prumo não trata", "a kind Prumo doesn't handle")
        case .semSuporte(let formato): idioma.texto("este Mac não grava \(formato.nome)", "this Mac can't write \(formato.nome)")
        case .ilegivel: idioma.texto("não abre como imagem", "doesn't open as an image")
        default: nil
        }
    }

    /// Cabeçalho do raio-x: "17 fora do prumo".
    public static func cabecalho(fora: Int, total: Int, _ idioma: Idioma) -> (titulo: String, detalhe: String) {
        if fora == 0 {
            return (idioma.texto("Tudo no prumo", "All in plumb"),
                    idioma.texto("\(total) de \(total) · nada a converter", "\(total) of \(total) · nothing to convert"))
        }
        return (idioma.texto("\(fora) fora do prumo", "\(fora) out of plumb"),
                idioma.texto("de \(total) · converto só esses", "of \(total) · I'll convert only these"))
    }

    /// Texto do botão principal: "Converter 17".
    public static func botaoConverter(_ quantos: Int, _ idioma: Idioma) -> String {
        idioma.texto("Converter \(quantos)", "Convert \(quantos)")
    }
}
