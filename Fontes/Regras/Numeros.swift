// Números como o Finder mostra, nos dois idiomas: 486 MB, 6,2 GB (6.2 GB em inglês), 2.400 px
// (2,400 px). Unidades decimais, como o Finder.

public enum Numeros {
    /// Inteiro com separador de milhar a partir de 10.000, e também em 4 dígitos, como o macOS faz
    /// em português ("2.400") e inglês ("2,400").
    public static func inteiro(_ valor: Int, _ idioma: Idioma) -> String {
        let negativo = valor < 0
        var digitos = String(abs(valor))
        guard digitos.count > 3 else { return (negativo ? "-" : "") + digitos }
        let separador = idioma == .portugues ? "." : ","
        var partes: [String] = []
        while digitos.count > 3 {
            partes.insert(String(digitos.suffix(3)), at: 0)
            digitos.removeLast(3)
        }
        partes.insert(digitos, at: 0)
        return (negativo ? "-" : "") + partes.joined(separator: separador)
    }

    /// Uma casa decimal, com a vírgula ou o ponto do idioma. Sem casa quando é ",0".
    public static func decimal(_ valor: Double, _ idioma: Idioma) -> String {
        let arredondado = (valor * 10).rounded() / 10
        let inteiroParte = Int(arredondado)
        let casa = Int((abs(arredondado - Double(inteiroParte)) * 10).rounded())
        if casa == 0 { return inteiro(inteiroParte, idioma) }
        return inteiro(inteiroParte, idioma) + (idioma == .portugues ? "," : ".") + String(casa)
    }

    /// Duração como o Finder mostra: "0:42", "12:05", "1:02:09".
    public static func duracao(_ segundos: Double) -> String {
        let total = max(0, Int(segundos.rounded()))
        let h = total / 3600, m = (total % 3600) / 60, s = total % 60
        let ss = s < 10 ? "0\(s)" : "\(s)"
        if h > 0 { return "\(h):" + (m < 10 ? "0\(m)" : "\(m)") + ":" + ss }
        return "\(m):" + ss
    }

    /// Tamanho de arquivo em unidades decimais: "820 KB", "4,2 MB", "486 MB", "6,2 GB".
    public static func bytes(_ valor: Int64, _ idioma: Idioma) -> String {
        TamanhoDeArquivo.texto(bytes: Int(clamping: valor), idioma: idioma)
    }
}

/// Tamanho de arquivo como o Finder mostra, copiado do Review (Fontes/Regras/FichaTecnica.swift de
/// lá) por ser base comum: o mesmo número nos dois apps. Sai daqui quando existir o pacote comum.
public enum TamanhoDeArquivo {
    private static let unidades = ["KB", "MB", "GB", "TB"]

    public static func texto(bytes: Int, idioma: Idioma) -> String {
        guard bytes >= 1000 else { return bytes == 1 ? "1 byte" : "\(max(bytes, 0)) bytes" }

        var nivel = 1
        var divisor = 1000
        while nivel < unidades.count, bytes / divisor >= 1000 {
            nivel += 1
            divisor *= 1000
        }

        // O arredondamento pode chegar a 1000 da unidade e passar para a próxima.
        while true {
            let unidade = unidades[nivel - 1]
            if nivel > 1, bytes < 10 * divisor {
                let decimos = arredondar(bytes * 10, divisor)
                if decimos < 100 { return "\(decimos / 10)\(idioma.texto(",", "."))\(decimos % 10) \(unidade)" }
                return "10 \(unidade)"
            }
            let inteiro = arredondar(bytes, divisor)
            if inteiro >= 1000, nivel < unidades.count {
                nivel += 1
                divisor *= 1000
                continue
            }
            return "\(inteiro) \(unidade)"
        }
    }

    /// Divisão com arredondamento para o mais próximo, meio para cima.
    private static func arredondar(_ valor: Int, _ divisor: Int) -> Int {
        (valor + divisor / 2) / divisor
    }
}
