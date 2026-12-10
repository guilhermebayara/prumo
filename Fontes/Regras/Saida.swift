// Nomes de saída. Nada aqui toca em arquivo: o Motor pergunta os nomes que já existem na pasta e
// recebe o nome livre. O disco do Mac não diferencia maiúscula de minúscula, então a comparação
// também não diferencia.

public enum NomesDeSaida {
    /// Separa "IMG_4821.HEIC" em ("IMG_4821", "HEIC"). Arquivo sem extensão volta com extensão vazia.
    public static func separar(_ nome: String) -> (base: String, extensao: String) {
        guard let ponto = nome.lastIndex(of: "."), ponto != nome.startIndex else { return (nome, "") }
        return (String(nome[..<ponto]), String(nome[nome.index(after: ponto)...]))
    }

    /// Nome do arquivo de saída: a base do original com a extensão do formato. Quando o formato não
    /// muda, a extensão do original fica como estava ("foto.JPEG" continua "foto.JPEG").
    public static func nome(original: String, formato: FormatoDeImagem) -> String {
        let (base, extensao) = separar(original)
        if formato.extensoesEquivalentes.contains(extensao.lowercased()) {
            return original
        }
        return base + "." + formato.extensao
    }

    /// O mesmo para vídeo: a extensão de saída é fixa ("clipe.MOV" vira "clipe.mp4"; "clipe.MP4"
    /// continua "clipe.MP4").
    public static func nome(original: String, extensao saida: String) -> String {
        let (base, extensao) = separar(original)
        if extensao.lowercased() == saida.lowercased() { return original }
        return base + "." + saida
    }

    /// O primeiro nome livre: "foto.jpg", "foto 2.jpg", "foto 3.jpg".
    public static func livre(_ desejado: String, existentes: Set<String>) -> String {
        let ocupados = Set(existentes.map(chave))
        if !ocupados.contains(chave(desejado)) { return desejado }
        let (base, extensao) = separar(desejado)
        var n = 2
        while true {
            let candidato = extensao.isEmpty ? "\(base) \(n)" : "\(base) \(n).\(extensao)"
            if !ocupados.contains(chave(candidato)) { return candidato }
            n += 1
        }
    }

    /// O nome como um volume sem distinção de caixa o compara. Subir e descer a caixa leva "Σ" e
    /// "ς" a "σ", o que `lowercased` sozinho não faz. Dobrar a mais só deixa a escolha mais cautelosa.
    public static func chave(_ nome: String) -> String {
        nome.uppercased().lowercased()
    }

    /// Nome da pasta nova ao lado do lote: "Prontos", "Prontos 2"... ("Done" em inglês).
    public static func pastaNova(existentes: Set<String>, _ idioma: Idioma) -> String {
        livre(idioma.texto("Prontos", "Done"), existentes: existentes)
    }

    /// Nome do arquivo temporário, escondido, na mesma pasta da saída. Fica na mesma pasta para que
    /// a troca final seja só renomear, sem cópia entre discos.
    public static func temporario(identificador: String, extensao: String) -> String {
        ".prumo-\(identificador).\(extensao)"
    }

    /// Se a saída ocupa o mesmo nome do original (só acontece quando o formato não muda).
    public static func mesmoNome(_ a: String, _ b: String) -> Bool {
        chave(a) == chave(b)
    }
}
