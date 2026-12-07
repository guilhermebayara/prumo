import Regras
import SwiftUI

/// A bancada vazia: um arquivo ou um lote, e as receitas para começar por elas.
struct Chegada: View {
    let bancada: Bancada

    var body: some View {
        VStack(spacing: 24) {
            HStack(spacing: 14) {
                Cartao(
                    titulo: String(localized: "Um arquivo"),
                    detalhe: String(localized: "Abre direto nos ajustes, com antes e depois."),
                    simbolo: "photo"
                ) { bancada.abrir() }
                Cartao(
                    titulo: String(localized: "Um lote"),
                    detalhe: String(localized: "Raio-x agrupado por motivo, ajustes para o lote todo."),
                    simbolo: "square.stack.3d.up"
                ) { bancada.abrir() }
            }
            .frame(width: 640)

            HStack(spacing: 6) {
                Text("Solte em qualquer lugar da janela ou no ícone do Dock.")
                Tecla(texto: "⌘O")
                Text("abre o Finder.")
            }
            .foregroundStyle(Cores.tintaSecundaria)

            VStack(alignment: .leading, spacing: 8) {
                Text("Ou comece pela receita")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(Cores.tintaSecundaria)
                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 10, alignment: .top), count: 3), spacing: 10) {
                    ForEach(CatalogoDeReceitas.todas) { receita in
                        Button { bancada.abrir(receita: receita) } label: {
                            VStack(alignment: .leading, spacing: 5) {
                                PesoDeLatao()
                                Text(receita.nome(.doApp))
                                    .font(.system(size: 13, weight: .semibold))
                                Text(receita.resumo(.doApp))
                                    .font(.system(size: 12))
                                    .foregroundStyle(Cores.tintaSecundaria)
                                    .lineLimit(2)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(12)
                            .background(Cores.cartao, in: .rect(cornerRadius: 12))
                            .overlay(RoundedRectangle(cornerRadius: 12).strokeBorder(Cores.fio))
                            .contentShape(.rect(cornerRadius: 12))
                        }
                        .buttonStyle(.plain)
                        .help(Text(verbatim: receita.ficha(.doApp)))
                    }
                }
            }
            .frame(width: 640)
        }
        .padding(32)
    }
}

private struct Cartao: View {
    let titulo: String
    let detalhe: String
    let simbolo: String
    let acao: () -> Void
    @State private var sobre = false

    var body: some View {
        Button(action: acao) {
            VStack(spacing: 10) {
                Image(systemName: simbolo)
                    .font(.system(size: 26, weight: .light))
                    .foregroundStyle(Cores.lataoTexto)
                Text(titulo)
                    .font(Tipos.titulo(21))
                Text(detalhe)
                    .foregroundStyle(Cores.tintaSecundaria)
                    .multilineTextAlignment(.center)
                    .lineSpacing(2)
            }
            .padding(20)
            .frame(maxWidth: .infinity)
            .frame(height: 230)
            .background(sobre ? Cores.cartao : .clear, in: .rect(cornerRadius: 20))
            .overlay(
                RoundedRectangle(cornerRadius: 20)
                    .strokeBorder(sobre ? Cores.latao : Cores.fioForte, style: StrokeStyle(lineWidth: 1.5, dash: [6, 5]))
            )
            .contentShape(.rect(cornerRadius: 20))
        }
        .buttonStyle(.plain)
        .onHover { sobre = $0 }
    }
}
