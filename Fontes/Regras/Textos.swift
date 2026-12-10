// Textos com número ou nome, que o app mostra pelo idioma do sistema (Idioma.doApp). Textos fixos
// ficam no catálogo do app (App/Recursos/Localizable.xcstrings).

public enum Etapa: Int, Sendable, Hashable, CaseIterable, Comparable {
    case chegada, raioX, fila, entrega

    public static func < (a: Etapa, b: Etapa) -> Bool { a.rawValue < b.rawValue }

    public func nome(_ idioma: Idioma) -> String {
        switch self {
        case .chegada: idioma.texto("Chegada", "Arrival")
        case .raioX: idioma.texto("Raio-x", "X-ray")
        case .fila: idioma.texto("Fila", "Queue")
        case .entrega: idioma.texto("Entrega", "Delivery")
        }
    }
}

public enum Textos {
    /// "Lendo 24 arquivos… 21 lidos. Nada foi alterado."
    public static func lendo(total: Int, lidos: Int, _ idioma: Idioma) -> String {
        idioma.texto("Lendo \(total) arquivos… \(lidos) lidos. Nada foi alterado.",
                     "Reading \(total) files… \(lidos) read. Nothing was changed.")
    }

    /// "Convertendo 4 de 17"
    public static func convertendo(feitos: Int, total: Int, _ idioma: Idioma) -> String {
        idioma.texto("Convertendo \(min(feitos + 1, total)) de \(total)", "Converting \(min(feitos + 1, total)) of \(total)")
    }

    /// Linha de baixo da fila.
    public static func filaDetalhe(intactos: Int, originais: Originais, _ idioma: Idioma) -> String {
        if intactos == 0 { return idioma.texto("os originais estão a salvo até cada arquivo ficar pronto", "originals stay safe until each file is done") }
        switch originais {
        case .pastaNova where intactos == 1:
            return idioma.texto("o 1 no prumo já foi copiado para a pasta nova", "the 1 in plumb was already copied to the new folder")
        case .pastaNova:
            return idioma.texto("os \(intactos) no prumo já foram copiados para a pasta nova",
                                "the \(intactos) in plumb were already copied to the new folder")
        case .lixeira where intactos == 1, .sobrescrever where intactos == 1:
            return idioma.texto("o 1 no prumo fica onde está", "the 1 in plumb stays where it is")
        case .lixeira, .sobrescrever:
            return idioma.texto("os \(intactos) no prumo ficam onde estão", "the \(intactos) in plumb stay where they are")
        }
    }

    /// Resumo do lote pronto: "24 arquivos prontos, de 6,2 GB para 3,9 GB."
    public static func pronto(arquivos: Int, antes: Int64, depois: Int64, _ idioma: Idioma) -> String {
        let a = Numeros.bytes(antes, idioma)
        let d = Numeros.bytes(depois, idioma)
        if arquivos == 1 {
            return idioma.texto("1 arquivo pronto, de \(a) para \(d).", "1 file done, from \(a) to \(d).")
        }
        return idioma.texto("\(arquivos) arquivos prontos, de \(a) para \(d).", "\(arquivos) files done, from \(a) to \(d).")
    }

    /// "17 convertidos, 7 intactos."
    public static func contagemPronto(convertidos: Int, intactos: Int, falhas: Int, _ idioma: Idioma) -> String {
        var partes = [idioma.texto("\(convertidos) convertidos", "\(convertidos) converted")]
        if intactos > 0 { partes.append(idioma.texto("\(intactos) intactos", "\(intactos) untouched")) }
        if falhas > 0 { partes.append(idioma.texto("\(falhas) com problema", "\(falhas) with a problem")) }
        return partes.joined(separator: ", ") + "."
    }

    /// O que aconteceu com os originais, em uma linha.
    public static func originaisNoFim(_ originais: Originais, naLixeira: Int, sobrescritos: Int, pasta: String?, _ idioma: Idioma) -> String {
        switch originais {
        case .pastaNova:
            let nome = pasta ?? idioma.texto("Prontos", "Done")
            return idioma.texto("Tudo na pasta \(nome), ao lado do lote. Os originais não foram tocados.",
                                "Everything is in the \(nome) folder, next to the batch. Originals were not touched.")
        case .lixeira, .sobrescrever:
            var partes: [String] = []
            if sobrescritos > 0 {
                partes.append(idioma.texto("\(sobrescritos) originais sobrescritos", "\(sobrescritos) originals overwritten"))
            }
            if naLixeira > 0 {
                partes.append(idioma.texto("\(naLixeira) originais na Lixeira, de onde dá para recuperar",
                                           "\(naLixeira) originals in the Trash, where you can get them back"))
            }
            if partes.isEmpty { return idioma.texto("Nenhum original mudou de lugar.", "No original was moved.") }
            return partes.joined(separator: "; ") + "."
        }
    }

    /// Aviso antes de converter, conforme o que acontece com os originais.
    public static func avisoDosOriginais(_ originais: Originais, _ idioma: Idioma) -> String? {
        switch originais {
        case .pastaNova: nil
        case .lixeira:
            idioma.texto("Os originais convertidos vão para a Lixeira depois que cada saída for conferida. Dá para recuperar de lá.",
                         "Converted originals go to the Trash after each output is checked. You can get them back from there.")
        case .sobrescrever:
            idioma.texto("Sobrescrever não tem volta: o original some no lugar da saída. Quando o formato muda, o original vai para a Lixeira.",
                         "Overwriting can't be undone: the output replaces the original. When the format changes, the original goes to the Trash.")
        }
    }

    /// Sugestão de receita depois do raio-x.
    public static func sugestao(fotos: Int, heic: Int, videos: Int = 0, ultima: Receita?, _ idioma: Idioma) -> String {
        var partes: [String] = []
        if fotos > 0 || videos == 0 {
            var foto = fotos == 1 ? idioma.texto("1 foto", "1 photo") : idioma.texto("\(fotos) fotos", "\(fotos) photos")
            if heic > 0 { foto += idioma.texto(", \(heic) em HEIC", ", \(heic) in HEIC") }
            partes.append(foto)
        }
        if videos > 0 {
            partes.append(videos == 1 ? idioma.texto("1 vídeo", "1 video") : idioma.texto("\(videos) vídeos", "\(videos) videos"))
        }
        var frase = partes.joined(separator: idioma.texto(" e ", " and ")) + "."
        if let ultima {
            frase += idioma.texto(" No último lote você usou ", " Last batch you used ") + ultima.nome(idioma) + "."
        }
        return frase
    }

    /// Receita sugerida: a do último lote; sem ela, HEIC para JPEG quando há HEIC, e Memórias no resto.
    /// Com mais vídeo que foto, o perfil de telão em H.264 (ou a última receita, se for de vídeo).
    public static func receitaSugerida(heic: Int, fotos: Int = 0, videos: Int = 0, ultima: Receita?) -> Receita {
        if videos > fotos {
            if let ultima, ultima.video != nil { return ultima }
            return CatalogoDeReceitas.telaoH264
        }
        if let ultima, ultima.video == nil || fotos == 0 { return ultima }
        return heic > 0 ? CatalogoDeReceitas.heicParaJPEG : CatalogoDeReceitas.memorias
    }

    /// Estimativa do arquivo avulso: "Estimado: 212 KB (era 486 KB)".
    public static func estimativa(depois: Int64, antes: Int64, _ idioma: Idioma) -> String {
        idioma.texto("Estimado: \(Numeros.bytes(depois, idioma)) (era \(Numeros.bytes(antes, idioma)))",
                     "Estimated: \(Numeros.bytes(depois, idioma)) (was \(Numeros.bytes(antes, idioma)))")
    }

    /// "2 ajustes seus"
    public static func ajustesSeus(_ quantos: Int, _ idioma: Idioma) -> String {
        quantos == 1 ? idioma.texto("1 ajuste seu", "1 change of yours") : idioma.texto("\(quantos) ajustes seus", "\(quantos) changes of yours")
    }

    /// Nome do lote: a pasta de onde vieram os arquivos, ou "Lote de 16:42".
    public static func nomeDoLote(pasta: String?, hora: String, _ idioma: Idioma) -> String {
        if let pasta, !pasta.isEmpty { return pasta }
        return idioma.texto("Lote das \(hora)", "Batch at \(hora)")
    }
}

/// Erros que chegam à tela, com o texto nos dois idiomas.
public enum ErroDoPrumo: Error, Sendable, Hashable {
    case naoAbriu
    case naoGravou
    case conferenciaFalhou
    case lixeiraFalhou
    /// O arquivo mudou entre a leitura e a troca com o original.
    case originalMudou
    /// A troca falhou e o original não voltou ao lugar; o texto diz onde ele está.
    case trocaIncerta(String, String)
    case originalForaDoLugar(String)
    /// A saída publicada na pasta nova não tem o tamanho conferido. O original não mudou, e nada
    /// foi apagado, porque o nome pode já ser de outro app.
    case saidaNaoConfere(String)
    case semSuporte(FormatoDeImagem)
    case cancelado
    /// A pessoa parou a fila no meio de um vídeo: a saída parcial foi descartada.
    case paradoNoMeio
    /// O ffmpeg não está dentro do app.
    case semFFmpeg
    case outro(String)

    public func texto(_ idioma: Idioma) -> String {
        switch self {
        case .naoAbriu: idioma.texto("Não consegui abrir o arquivo. O original ficou como estava.", "I couldn't open the file. The original is unchanged.")
        case .naoGravou: idioma.texto("Não consegui gravar a saída. O original ficou como estava.", "I couldn't write the output. The original is unchanged.")
        case .conferenciaFalhou: idioma.texto("A saída não passou na conferência e foi descartada. O original ficou como estava.", "The output failed its check and was discarded. The original is unchanged.")
        case .lixeiraFalhou: idioma.texto("Não consegui mandar o original para a Lixeira. Ele ficou onde estava, e a saída não foi gravada.", "I couldn't move the original to the Trash. It stayed where it was, and the output was not written.")
        case .originalMudou: idioma.texto("O arquivo mudou enquanto eu trabalhava nele. Não mexi no original, e a saída foi descartada.", "The file changed while I was working on it. I didn't touch the original, and the output was discarded.")
        case .trocaIncerta(let origem, let temp): idioma.texto("Confira o original em \(origem) e o arquivo de trabalho em \(temp).", "Check the original at \(origem) and the working file at \(temp).")
        case .originalForaDoLugar(let caminho): idioma.texto("A troca falhou e o original não voltou para o lugar. Ele está em \(caminho).", "The swap failed and the original couldn't go back. It is at \(caminho).")
        case .saidaNaoConfere(let caminho): idioma.texto("A saída em \(caminho) mudou depois da conferência. O original ficou como estava; confira esse arquivo antes de usar.", "The output at \(caminho) changed after its check. The original is unchanged; check that file before using it.")
        case .semSuporte(let formato): idioma.texto("Este Mac não grava \(formato.nome).", "This Mac can't write \(formato.nome).")
        case .cancelado: idioma.texto("Cancelado antes de começar. O original ficou como estava.", "Cancelled before it started. The original is unchanged.")
        case .paradoNoMeio: idioma.texto("Parado no meio. A saída foi descartada e o original ficou como estava.", "Stopped midway. The output was discarded and the original is unchanged.")
        case .semFFmpeg: idioma.texto("O ffmpeg não veio dentro do app. O original ficou como estava.", "ffmpeg is missing from the app. The original is unchanged.")
        case .outro(let detalhe): idioma.texto("Algo deu errado: \(detalhe)", "Something went wrong: \(detalhe)")
        }
    }
}
