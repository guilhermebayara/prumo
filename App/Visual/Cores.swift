import AppKit
import SwiftUI

// Cores da identidade Fio de latão (docs/briefs/telas.md; artefato
// https://claude.ai/artifact/JFHpiELwsFhq5Db7rBa1m4, páginas Identidade e Telas · Bancada), em
// escuro e claro. A Bancada foi desenhada no escuro; o claro segue a paleta clara da identidade.
//
// Regras da identidade: o latão marca a ação principal, a receita como objeto e o ajuste feito à
// mão; o azul fica só para o que já está certo (no prumo); a telha só para o que está fora do
// prumo. Os fundos são neutros com um fio de calor.
//
// A casca é desenhada pelo app, como no Review, no BFO e no Uai: barra lateral, linha do topo e
// painel usam estas cores, e não o material do sistema.
enum Cores {
    // MARK: Superfícies

    /// Centro da janela.
    static let fundo = Color(nsColor: .dinamica(claro: 0xFFFFFF, escuro: 0x14171D))
    /// Trilho de ambientes, um tom mais escuro que a barra lateral.
    static let trilho = Color(nsColor: .dinamica(claro: 0xEFEDE8, escuro: 0x111318))
    /// Barra lateral e topo dela.
    static let barraLateral = Color(nsColor: .dinamica(claro: 0xF6F5F2, escuro: 0x171A20))
    /// Painel de ajustes, à direita.
    static let painel = Color(nsColor: .dinamica(claro: 0xFAF9F6, escuro: 0x181B21))
    /// Linha de etapas.
    static let linhaDeEtapas = Color(nsColor: .dinamica(claro: 0xFBFAF8, escuro: 0x161920))
    /// Cartão: contagens, grupo aberto, receitas da chegada.
    static let cartao = Color(nsColor: .dinamica(claro: 0xF3F2EE, escuro: 0x1D212A))
    /// Fundo de controle: segmentado, menu.
    static let controle = Color(nsColor: .dinamica(claro: 0xECEBE7, escuro: 0x242935))
    /// Segmento escolhido.
    static let controleLigado = Color(nsColor: .dinamica(claro: 0xFFFFFF, escuro: 0x3A4152))
    /// Fio de 1 pt entre áreas.
    static let fio = Color(nsColor: .dinamica(claro: 0xE2E0DA, escuro: 0x2A2F3A))
    /// Fio forte: tracejado da chegada, borda do grupo aberto.
    static let fioForte = Color(nsColor: .dinamica(claro: 0xD8D5CE, escuro: 0x3A4050))
    /// Seleção na barra lateral e na sugestão: o marinho da suíte.
    static let selecao = Color(nsColor: .dinamica(claro: 0x23345C, alfaClaro: 0.12, escuro: 0x2B3D66))

    // MARK: Tinta

    static let tinta = Color(nsColor: .dinamica(claro: 0x1B1E24, escuro: 0xECEAE5))
    static let tintaSecundaria = Color(nsColor: .dinamica(claro: 0x5A606C, escuro: 0x9AA0AB))

    // MARK: Latão

    /// Latão preenchido: botão principal, progresso, ponto de ajuste à mão.
    static let latao = Color(nsColor: .dinamica(claro: 0x8E6418, escuro: 0xD1A24E))
    /// Texto sobre o latão preenchido.
    static let sobreLatao = Color(nsColor: .dinamica(claro: 0xFFFFFF, escuro: 0x1A1408))
    /// Latão em texto: rótulos, valores ajustados, avisos.
    static let lataoTexto = Color(nsColor: .dinamica(claro: 0x8E6418, escuro: 0xE8C27C))
    static let lataoFundo = Color(nsColor: .dinamica(claro: 0xFBF7EE, escuro: 0x2A2418))
    static let lataoBorda = Color(nsColor: .dinamica(claro: 0xE2D2AE, escuro: 0x5C4720))

    // MARK: Prumo

    /// No prumo: o que já está certo.
    static let noPrumo = Color(nsColor: .dinamica(claro: 0x2F63C8, escuro: 0x7FB0FF))
    static let noPrumoFundo = Color(nsColor: .dinamica(claro: 0xEEF3FC, escuro: 0x17223A))
    /// Fora do prumo: telha.
    static let fora = Color(nsColor: .dinamica(claro: 0xC4471F, escuro: 0xF2774E))
    static let foraFundo = Color(nsColor: .dinamica(claro: 0xFBEDE7, escuro: 0x2A1C17))
    static let foraBorda = Color(nsColor: .dinamica(claro: 0xF0C9B8, escuro: 0x5A2E20))
}

extension NSColor {
    /// Cor que muda com a aparência. Alto contraste segue o claro ou o escuro correspondente.
    static func dinamica(claro: UInt32, alfaClaro: CGFloat = 1, escuro: UInt32, alfaEscuro: CGFloat = 1) -> NSColor {
        NSColor(name: nil) { aparencia in
            let escura = aparencia.bestMatch(from: [.aqua, .darkAqua, .accessibilityHighContrastAqua, .accessibilityHighContrastDarkAqua])
            let ehEscura = escura == .darkAqua || escura == .accessibilityHighContrastDarkAqua
            return ehEscura ? NSColor(hex: escuro, alfa: alfaEscuro) : NSColor(hex: claro, alfa: alfaClaro)
        }
    }

    convenience init(hex: UInt32, alfa: CGFloat = 1) {
        self.init(
            srgbRed: CGFloat((hex >> 16) & 0xFF) / 255,
            green: CGFloat((hex >> 8) & 0xFF) / 255,
            blue: CGFloat(hex & 0xFF) / 255,
            alpha: alfa
        )
    }
}

/// Tipografia. A interface é SF, como todo app de Mac; a Fraunces fica só na marca e nos títulos
/// grandes (proposta A da identidade), e a ficha técnica sai em SF Mono, igual ao Review.
enum Tipos {
    /// Fraunces SemiBold, embutida no app (App/Recursos/Fontes, licença OFL). Sem ela, a serifa do
    /// sistema.
    static func titulo(_ tamanho: CGFloat) -> Font {
        if NSFont(name: "Fraunces-SemiBold", size: tamanho) != nil {
            return .custom("Fraunces-SemiBold", fixedSize: tamanho)
        }
        return .system(size: tamanho, weight: .semibold, design: .serif)
    }

    static func mono(_ tamanho: CGFloat, peso: Font.Weight = .regular) -> Font {
        .system(size: tamanho, weight: peso, design: .monospaced)
    }
}
