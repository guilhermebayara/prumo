import Regras
import SwiftUI

// Peças da casca, com as medidas da Bancada: topo de 52 pt, barra lateral de 210, painel de 340,
// linha de etapas de 34.

enum Medidas {
    static let linhaDoTopo: CGFloat = 52
    static let larguraDoTrilho: CGFloat = 56
    static let larguraDaBarraLateral: CGFloat = 210
    static let larguraDoPainel: CGFloat = 340
    static let linhaDeEtapas: CGFloat = 34
}

/// Fio de 1 pt entre áreas.
struct Fio: View {
    enum Direcao { case vertical, horizontal }
    var direcao: Direcao = .vertical

    var body: some View {
        switch direcao {
        case .vertical: Cores.fio.frame(width: 1)
        case .horizontal: Cores.fio.frame(height: 1)
        }
    }
}

/// Botão principal em latão: "Converter 17 ⌘↩".
struct BotaoDeLatao: ButtonStyle {
    @Environment(\.isEnabled) private var ativo

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 13, weight: .semibold))
            .foregroundStyle(Cores.sobreLatao)
            .padding(.horizontal, 14)
            .frame(height: 32)
            .background(Cores.latao.opacity(configuration.isPressed ? 0.85 : 1), in: .rect(cornerRadius: 8))
            .opacity(ativo ? 1 : 0.45)
            .contentShape(.rect(cornerRadius: 8))
    }
}

/// Botão secundário: fundo de controle com fio.
struct BotaoSecundario: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 13, weight: .semibold))
            .foregroundStyle(Cores.tinta)
            .padding(.horizontal, 14)
            .frame(height: 32)
            .background(Cores.controle.opacity(configuration.isPressed ? 0.7 : 1), in: .rect(cornerRadius: 8))
            .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(Cores.fio))
            .contentShape(.rect(cornerRadius: 8))
    }
}

/// Atalho em mono dentro de um botão ou de uma frase: "⌘↩".
struct Atalho: View {
    let texto: String
    var body: some View {
        Text(verbatim: texto)
            .font(Tipos.mono(11))
            .opacity(0.7)
    }
}

/// Tecla desenhada, como "⌘O" na frase da chegada.
struct Tecla: View {
    let texto: String
    var body: some View {
        Text(verbatim: texto)
            .font(Tipos.mono(11))
            .foregroundStyle(Cores.tintaSecundaria)
            .padding(.horizontal, 7)
            .padding(.vertical, 3)
            .background(Cores.controle, in: .rect(cornerRadius: 5))
    }
}

/// Segmentado desenhado pela casca, como "Motivo | Tipo | Nenhum" e "Manter | Remover".
struct Segmentado<Valor: Hashable>: View {
    let opcoes: [(Valor, String)]
    @Binding var escolha: Valor
    var larguraTotal = false

    var body: some View {
        HStack(spacing: 2) {
            ForEach(opcoes.indices, id: \.self) { indice in
                let opcao = opcoes[indice]
                let ligado = opcao.0 == escolha
                Button {
                    escolha = opcao.0
                } label: {
                    Text(verbatim: opcao.1)
                        .font(.system(size: 12, weight: ligado ? .semibold : .regular))
                        .foregroundStyle(ligado ? Cores.tinta : Cores.tintaSecundaria)
                        .lineLimit(1)
                        .padding(.horizontal, 9)
                        .frame(maxWidth: larguraTotal ? .infinity : nil, minHeight: 22)
                        .background(ligado ? Cores.controleLigado : .clear, in: .rect(cornerRadius: 5))
                        .contentShape(.rect)
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(ligado ? .isSelected : [])
            }
        }
        .padding(2)
        .background(Cores.controle, in: .rect(cornerRadius: 7))
    }
}

/// Ponto de latão: ajuste feito à mão, que vale só para o lote.
struct PontoDeLatao: View {
    var body: some View {
        Circle()
            .fill(Cores.latao)
            .frame(width: 6, height: 6)
            .help(Text("Ajustado à mão"))
            .accessibilityLabel(Text("Ajustado à mão"))
    }
}

/// O sinal de cada estado, com desenho além da cor (identidade, "Dentro do app"): fio reto é no
/// prumo, fio inclinado é fora do prumo, peso tracejado é trabalhando.
struct SinalDoPrumo: View {
    enum Estado { case noPrumo, fora, trabalhando, depois, falhou }
    let estado: Estado

    var body: some View {
        Canvas { contexto, tamanho in
            let w = tamanho.width
            let h = tamanho.height
            switch estado {
            case .noPrumo:
                var p = Path()
                p.move(to: CGPoint(x: w / 2, y: 0))
                p.addLine(to: CGPoint(x: w / 2, y: h))
                contexto.stroke(p, with: .color(Cores.noPrumo), lineWidth: 2)
            case .fora:
                var p = Path()
                p.move(to: CGPoint(x: w * 0.25, y: h * 0.05))
                p.addLine(to: CGPoint(x: w * 0.75, y: h * 0.95))
                contexto.stroke(p, with: .color(Cores.fora), lineWidth: 2)
            case .trabalhando:
                let r = min(w, h) * 0.3
                let circulo = Path(ellipseIn: CGRect(x: w / 2 - r, y: h / 2 - r, width: 2 * r, height: 2 * r))
                contexto.stroke(circulo, with: .color(Cores.latao), style: StrokeStyle(lineWidth: 2, dash: [3, 2]))
            case .depois:
                var p = Path()
                p.move(to: CGPoint(x: w / 2, y: h * 0.1))
                p.addLine(to: CGPoint(x: w / 2, y: h * 0.9))
                contexto.stroke(p, with: .color(Cores.tintaSecundaria), style: StrokeStyle(lineWidth: 2, dash: [2, 3]))
            case .falhou:
                var p = Path()
                p.move(to: CGPoint(x: w * 0.25, y: h * 0.25))
                p.addLine(to: CGPoint(x: w * 0.75, y: h * 0.75))
                p.move(to: CGPoint(x: w * 0.75, y: h * 0.25))
                p.addLine(to: CGPoint(x: w * 0.25, y: h * 0.75))
                contexto.stroke(p, with: .color(Cores.fora), lineWidth: 2)
            }
        }
        .frame(width: 16, height: 20)
        .accessibilityHidden(true)
    }
}

/// O peso de latão do ícone, pequeno, para a marca na linha do topo e nos cartões de receita.
struct PesoDeLatao: View {
    var cor: Color = Cores.lataoTexto
    var body: some View {
        Canvas { contexto, tamanho in
            let w = tamanho.width
            let h = tamanho.height
            var fio = Path()
            fio.move(to: CGPoint(x: w / 2, y: 0))
            fio.addLine(to: CGPoint(x: w / 2, y: h * 0.3))
            contexto.stroke(fio, with: .color(cor), lineWidth: 1.2)
            var peso = Path()
            peso.move(to: CGPoint(x: w * 0.25, y: h * 0.36))
            peso.addLine(to: CGPoint(x: w * 0.75, y: h * 0.36))
            peso.addLine(to: CGPoint(x: w * 0.75, y: h * 0.58))
            peso.addLine(to: CGPoint(x: w / 2, y: h))
            peso.addLine(to: CGPoint(x: w * 0.25, y: h * 0.58))
            peso.closeSubpath()
            contexto.fill(peso, with: .color(cor))
        }
        .frame(width: 10, height: 14)
        .accessibilityHidden(true)
    }
}

extension View {
    /// Faixa que arrasta a janela, como a barra de título que a casca esconde.
    func arrastaAJanela() -> some View {
        background {
            Color.clear
                .contentShape(.rect)
                .gesture(WindowDragGesture())
        }
        .allowsWindowActivationEvents(true)
    }
}
