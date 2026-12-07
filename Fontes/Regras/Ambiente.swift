// Ambientes do Prumo (docs/briefs/ambientes.md; Gui, 07/12). A Bancada é o lugar geral; cada
// ambiente é um recorte dela com receita padrão, sobre o mesmo lote. Pendrive, Entrega e
// Compactar entram no trilho quando ganharem motor (Gui, 07/12: "Entram quando funcionarem").

public enum Ambiente: String, CaseIterable, Sendable, Hashable, Codable {
    case bancada, comprimir, converter, pendrive, entrega, compactar

    /// Os ambientes que já funcionam e aparecem no trilho, na ordem dele.
    public static let noTrilho: [Ambiente] = allCases.filter(\.funciona)

    public var funciona: Bool {
        switch self {
        case .bancada, .comprimir, .converter: true
        case .pendrive, .entrega, .compactar: false
        }
    }

    /// O número do atalho: ⌘1 a ⌘6, e ⌥⌘ com o número para a janela pequena.
    public var numero: Int { Ambiente.allCases.firstIndex(of: self)! + 1 }

    public var recorte: Bool { self != .bancada }

    /// Símbolo do SF Symbols no trilho.
    public var simbolo: String {
        switch self {
        case .bancada: "table.furniture"
        case .comprimir: "arrow.down.right.and.arrow.up.left"
        case .converter: "arrow.left.arrow.right"
        case .pendrive: "externaldrive"
        case .entrega: "paperplane"
        case .compactar: "archivebox"
        }
    }

    public func nome(_ idioma: Idioma) -> String {
        switch self {
        case .bancada: idioma.texto("Bancada", "Bench")
        case .comprimir: idioma.texto("Comprimir", "Compress")
        case .converter: idioma.texto("Converter", "Convert")
        case .pendrive: idioma.texto("Pendrive", "Flash Drive")
        case .entrega: idioma.texto("Entrega", "Delivery")
        case .compactar: idioma.texto("Compactar", "Archive")
        }
    }

    /// O pé da barra lateral e a porta da janela pequena.
    public func dica(_ idioma: Idioma) -> String {
        switch self {
        case .bancada: idioma.texto("Solte arquivos ou pastas em qualquer lugar da janela.", "Drop files or folders anywhere in the window.")
        case .comprimir: idioma.texto("Solte fotos aqui para comprimir.", "Drop photos here to compress.")
        case .converter: idioma.texto("Solte arquivos aqui para trocar o formato.", "Drop files here to change their format.")
        case .pendrive, .entrega, .compactar: ""
        }
    }

    /// A receita que vem marcada num lote novo do ambiente.
    public var receitaPadrao: Receita? {
        switch self {
        case .comprimir: CatalogoDeReceitas.memorias
        case .converter: CatalogoDeReceitas.heicParaJPEG
        case .bancada, .pendrive, .entrega, .compactar: nil
        }
    }

    /// A receita que vem marcada quando o lote novo do ambiente só tem vídeo.
    public var receitaPadraoDeVideo: Receita? {
        self == .converter ? CatalogoDeReceitas.telaoH264 : nil
    }

    /// Os campos dos ajustes que o painel do ambiente mostra. Na Bancada, todos.
    public var campos: Set<CampoDosAjustes> {
        switch self {
        case .converter: [.formato, .qualidade, .metadados, .codecDoVideo, .qualidadeDoVideo]
        default: Set(CampoDosAjustes.allCases)
        }
    }

    /// Campos mexidos que o recorte esconde: o ambiente avisa que foram feitos na Bancada.
    public func foraDoRecorte(_ mexidos: Set<CampoDosAjustes>) -> Set<CampoDosAjustes> {
        mexidos.subtracting(campos)
    }

    /// Ambiente sugerido para o que chegou, com o motivo. A sugestão nunca escolhe sozinha.
    public static func sugerido(formatos: [FormatoDeImagem?]) -> (ambiente: Ambiente, motivo: (Idioma) -> String) {
        let imagens = formatos.compactMap { $0 }
        guard !formatos.isEmpty, imagens.count == formatos.count else {
            return (.bancada, { $0.texto("mistura de tipos", "mixed file types") })
        }
        let heic = imagens.filter { $0 == .heic }.count
        if heic * 2 > imagens.count {
            return (.converter, { $0.texto("fotos HEIC", "HEIC photos") })
        }
        return (.comprimir, { $0.texto("só fotos e imagens", "photos and images only") })
    }
}

/// Textos dos ambientes que não são nomes.
public enum TextosDosAmbientes {
    public static func em(_ ambiente: Ambiente, _ idioma: Idioma) -> String {
        idioma.texto("Em \(ambiente.nome(.portugues))", "In \(ambiente.nome(.ingles))")
    }

    public static func veioDe(_ ambiente: Ambiente, _ idioma: Idioma) -> String {
        idioma.texto("veio do \(ambiente.nome(.portugues)) · ⌘\(ambiente.numero) volta",
                     "from \(ambiente.nome(.ingles)) · ⌘\(ambiente.numero) goes back")
    }

    public static func ajustesNaBancada(_ quantos: Int, _ idioma: Idioma) -> String {
        quantos == 1
            ? idioma.texto("1 ajuste feito na Bancada", "1 change made in the Bench")
            : idioma.texto("\(quantos) ajustes feitos na Bancada", "\(quantos) changes made in the Bench")
    }

    public static func todosNaBancada(_ idioma: Idioma) -> String {
        idioma.texto("Todos os ajustes na Bancada", "All settings in the Bench")
    }

    public static func janelaPequena(_ ambiente: Ambiente, _ idioma: Idioma) -> String {
        idioma.texto("\(ambiente.nome(.portugues)) em janela pequena", "\(ambiente.nome(.ingles)) in Small Window")
    }

    public static func abrirEm(_ ambiente: Ambiente, _ idioma: Idioma) -> String {
        idioma.texto("Abrir em \(ambiente.nome(.portugues))", "Open in \(ambiente.nome(.ingles))")
    }

    public static func botao(_ ambiente: Ambiente, quantos: Int, _ idioma: Idioma) -> String {
        "\(ambiente == .comprimir ? idioma.texto("Comprimir", "Compress") : idioma.texto("Converter", "Convert")) \(quantos)"
    }

    public static func vaoMudar(_ mudam: Int, seguem: Int, _ idioma: Idioma) -> String {
        idioma.texto(mudam == 1 ? "1 vai mudar" : "\(mudam) vão mudar", mudam == 1 ? "1 will change" : "\(mudam) will change")
            + " · " + idioma.texto(seguem == 1 ? "1 segue" : "\(seguem) seguem", seguem == 1 ? "1 stays as it is" : "\(seguem) stay as they are")
    }

    public static func originaisNoRodape(_ originais: Originais, _ idioma: Idioma) -> String {
        switch originais {
        case .pastaNova: idioma.texto("originais ficam onde estão", "originals stay where they are")
        case .lixeira: idioma.texto("originais vão para a Lixeira", "originals go to the Trash")
        case .sobrescrever: idioma.texto("originais são substituídos", "originals are replaced")
        }
    }

    public static func originaisNoPainel(_ originais: Originais, _ idioma: Idioma) -> String {
        switch originais {
        case .pastaNova: idioma.texto("Ficam onde estão. O resultado vai para uma pasta nova ao lado.",
                                      "They stay where they are. The result goes to a new folder next to them.")
        case .lixeira: idioma.texto("Vão para a Lixeira depois que a saída for conferida. O resultado fica ao lado.",
                                    "They go to the Trash once the output is checked. The result goes next to them.")
        case .sobrescrever: idioma.texto("A saída toma o lugar do original. Quando o formato muda, o original vai para a Lixeira.",
                                         "The output replaces the original. When the format changes, the original goes to the Trash.")
        }
    }

    public static func soltarEm(_ ambiente: Ambiente, _ idioma: Idioma) -> String {
        idioma.texto("Soltar em \(ambiente.nome(.portugues))", "Drop in \(ambiente.nome(.ingles))")
    }

    public static func favorita(_ idioma: Idioma) -> String { idioma.texto("favorita", "favorite") }
    public static func favoritas(_ idioma: Idioma) -> String { idioma.texto("Favoritas", "Favorites") }
    public static func ambiente(_ idioma: Idioma) -> String { idioma.texto("Ambiente", "Workspace") }
    public static func tirarDasFavoritas(_ idioma: Idioma) -> String { idioma.texto("Tirar das favoritas", "Remove from Favorites") }
    public static func favoritaNoTrilho(_ idioma: Idioma) -> String { idioma.texto("Favorita no trilho", "Favorite in the Rail") }
    public static func receita(_ idioma: Idioma) -> String { idioma.texto("Receita", "Recipe") }
    public static func abrirPasta(_ idioma: Idioma) -> String { idioma.texto("Abrir pasta", "Open Folder") }
    public static func novaPasta(_ idioma: Idioma) -> String { idioma.texto("vão para uma pasta nova ao lado", "they go to a new folder next to them") }

    /// Contagem por troca de formato no Converter: "13 fotos", "2 seguem".
    public static func fotos(_ quantas: Int, _ idioma: Idioma) -> String {
        quantas == 1 ? idioma.texto("1 foto", "1 photo") : idioma.texto("\(quantas) fotos", "\(quantas) photos")
    }

    public static func seguem(_ quantos: Int, _ idioma: Idioma) -> String {
        idioma.texto("\(quantos) seguem", quantos == 1 ? "1 stays" : "\(quantos) stay")
    }

    public static func semReceita(_ idioma: Idioma) -> String { idioma.texto("Sem receita", "No recipe") }
    public static func pronto(_ idioma: Idioma) -> String { idioma.texto("Pronto", "Done") }

    /// "14 arquivos · 38,6 MB" na linha do topo.
    public static func arquivos(_ quantos: Int, bytes: Int64, _ idioma: Idioma) -> String {
        let contagem = quantos == 1 ? idioma.texto("1 arquivo", "1 file") : idioma.texto("\(quantos) arquivos", "\(quantos) files")
        return bytes > 0 ? "\(contagem) · \(Numeros.bytes(bytes, idioma))" : contagem
    }

    /// Os passos da linha de etapas num recorte: Chegada, o ambiente, Pronto.
    public static func passos(_ ambiente: Ambiente, _ idioma: Idioma) -> [String] {
        [Etapa.chegada.nome(idioma), ambiente.nome(idioma), pronto(idioma)]
    }

    public static func passo(_ etapa: Etapa) -> Int {
        switch etapa {
        case .chegada: 0
        case .raioX, .fila: 1
        case .entrega: 2
        }
    }

    public static func semMudanca(_ idioma: Idioma) -> String { idioma.texto("sem mudança", "unchanged") }
    public static func antes(_ idioma: Idioma) -> String { idioma.texto("antes", "before") }
    public static func depoisEstimado(_ idioma: Idioma) -> String { idioma.texto("depois, estimado", "after, estimated") }
    public static func depois(_ idioma: Idioma) -> String { idioma.texto("depois", "after") }

    public static func videos(_ quantos: Int, _ idioma: Idioma) -> String {
        quantos == 1 ? idioma.texto("1 vídeo", "1 video") : idioma.texto("\(quantos) vídeos", "\(quantos) videos")
    }
}

/// Rótulos do painel dos ambientes, nos dois idiomas.
public enum RotuloDoRecorte: Sendable {
    case resultado, igual, leve, formato, manter, tamanho, limitarLado, ladoMaior, metadados
    case localizacaoECamera, remover, originais, mudar, pastaNova, lixeira, sobrescrever, imagem, qualidade
    case video, codec

    public func texto(_ idioma: Idioma) -> String {
        switch self {
        case .resultado: idioma.texto("Resultado", "Result")
        case .igual: idioma.texto("Igual", "Same")
        case .leve: idioma.texto("Leve", "Light")
        case .formato: idioma.texto("Formato", "Format")
        case .manter: idioma.texto("Manter", "Keep")
        case .tamanho: idioma.texto("Tamanho", "Size")
        case .limitarLado: idioma.texto("Limitar lado maior", "Limit longest side")
        case .ladoMaior: idioma.texto("Lado maior", "Longest side")
        case .metadados: idioma.texto("Metadados", "Metadata")
        case .localizacaoECamera: idioma.texto("Localização e câmera", "Location and camera")
        case .remover: idioma.texto("Remover", "Remove")
        case .originais: idioma.texto("Originais", "Originals")
        case .mudar: idioma.texto("Mudar…", "Change…")
        case .pastaNova: idioma.texto("Pasta nova ao lado", "New folder next to them")
        case .lixeira: idioma.texto("Mover para a Lixeira", "Move to Trash")
        case .sobrescrever: idioma.texto("Sobrescrever", "Overwrite")
        case .imagem: idioma.texto("Imagem", "Image")
        case .qualidade: idioma.texto("Qualidade", "Quality")
        case .video: idioma.texto("Vídeo", "Video")
        case .codec: "Codec"
        }
    }

    /// O que o perfil de tela faz, embaixo da escolha do codec.
    public static func explicaVideo(_ ajustes: AjustesDeVideo, _ idioma: Idioma) -> String {
        let codec = ajustes.codec == .h264
            ? idioma.texto("H.264 pelo hardware do Mac", "H.264 on the Mac's hardware encoder")
            : idioma.texto("MPEG-4 Part 2, para os players que só aceitam ele", "MPEG-4 Part 2, for players that only take it")
        return codec + idioma.texto(
            ", em MP4 com áudio AAC 48 kHz, SDR de 8 bits e quadros constantes. Resolução e formato de quadro ficam como vieram.",
            ", in MP4 with AAC 48 kHz audio, 8-bit SDR and a constant frame rate. Resolution and aspect stay as they came.")
    }

    /// Qualidade de cada resultado do Comprimir.
    public static let qualidadeIgual = 82
    public static let qualidadeLeve = 70

    public static func explicaResultado(_ qualidade: Int, formato: FormatoDeImagem?, _ idioma: Idioma) -> String {
        let nome = formato?.nome ?? idioma.texto("o formato de cada arquivo", "each file's format")
        switch qualidade {
        case qualidadeIgual: return idioma.texto("Igual à vista: \(nome) \(qualidade), sem diferença perceptível.",
                                                 "Same to the eye: \(nome) \(qualidade), no visible difference.")
        case qualidadeLeve: return idioma.texto("Leve: \(nome) \(qualidade), arquivo menor, com diferença só em detalhe fino.",
                                                "Light: \(nome) \(qualidade), smaller file, difference only in fine detail.")
        default: return idioma.texto("Qualidade \(qualidade), escolhida na receita ou na Bancada.",
                                     "Quality \(qualidade), set by the recipe or in the Bench.")
        }
    }

    public static func explicaFormato(_ formato: FormatoDeImagem?, soHEIC: Bool, _ idioma: Idioma) -> String {
        if soHEIC { return idioma.texto("Só o que chega em HEIC muda; o resto segue como está.", "Only HEIC files change; the rest stay as they are.") }
        guard let formato else { return idioma.texto("Cada arquivo fica no formato em que chegou.", "Each file keeps the format it arrived in.") }
        return idioma.texto("Tudo sai em \(formato.nome).", "Everything comes out as \(formato.nome).")
    }

    /// A linha de cada arquivo no Comprimir: "HEIC · 4032×3024 · vira JPEG 3000 px".
    public static func destino(_ ficha: FichaDeImagem, ajustes: AjustesDeImagem, muda: Bool, _ idioma: Idioma) -> String {
        let base = "\(ficha.formato.nome) · \(ficha.largura)×\(ficha.altura)"
        guard muda else { return base + " · " + idioma.texto("segue intacto", "stays as is") }
        let saida = ajustes.formatoDeSaida(para: ficha.formato)
        let lado = min(ficha.maiorLado, ajustes.ladoMaximo ?? ficha.maiorLado)
        if saida == ficha.formato {
            return base + " · " + idioma.texto("fica \(saida.nome) \(lado) px", "stays \(saida.nome) \(lado) px")
        }
        return base + " · " + idioma.texto("vira \(saida.nome) \(lado) px", "becomes \(saida.nome) \(lado) px")
    }

    /// "-56%".
    public static func reducao(antes: Int64, depois: Int64) -> String {
        guard antes > 0 else { return "" }
        let pct = Int((Double(depois - antes) / Double(antes) * 100).rounded())
        return pct > 0 ? "+\(pct)%" : "\(pct)%"
    }

    /// Resumo à direita do Comprimir: "13 fotos HEIC e 1 PNG".
    public static func resumoDosFormatos(_ formatos: [FormatoDeImagem], _ idioma: Idioma) -> String {
        var contagem: [(FormatoDeImagem, Int)] = []
        for formato in formatos {
            if let i = contagem.firstIndex(where: { $0.0 == formato }) { contagem[i].1 += 1 } else { contagem.append((formato, 1)) }
        }
        contagem.sort { $0.1 > $1.1 }
        let partes = contagem.map { "\($0.1) \($0.0.nome)" }
        guard partes.count > 1 else { return partes.first ?? "" }
        return partes.dropLast().joined(separator: ", ") + idioma.texto(" e ", " and ") + partes.last!
    }
}
