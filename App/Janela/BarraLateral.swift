import Motor
import Regras
import SwiftUI

/// A barra lateral é feita de lugares (docs/briefs/telas.md): Na bancada, com os lotes abertos, e
/// Destinos. Nesta versão o destino é Prontos, a pasta nova ao lado de cada lote; pendrive e
/// cliente chegam com as próximas frentes.
struct BarraLateral: View {
    let bancada: Bancada

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Secao(titulo: String(localized: "Na bancada"))
            if bancada.lotes.isEmpty {
                Text("Nada ainda")
                    .foregroundStyle(Cores.tintaSecundaria)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 7)
            }
            ForEach(bancada.lotes) { lote in
                LinhaDoLote(lote: lote, selecionado: bancada.selecionado == lote.id)
                    .onTapGesture { bancada.selecionado = lote.id }
                    .contextMenu {
                        Button("Tirar da bancada") { bancada.tirar(lote) }
                    }
            }

            Secao(titulo: String(localized: "Destinos"))
            Button {
                bancada.lote?.mostrarNoFinder()
            } label: {
                HStack(spacing: 9) {
                    Image(systemName: "folder")
                        .foregroundStyle(Cores.tintaSecundaria)
                        .frame(width: 16)
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Prontos")
                        Text("pasta nova ao lado de cada lote")
                            .font(Tipos.mono(10))
                            .foregroundStyle(Cores.tintaSecundaria)
                    }
                    Spacer(minLength: 0)
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 7)
                .contentShape(.rect)
            }
            .buttonStyle(.plain)
            .disabled(bancada.lote?.etapa != .entrega)
            .help(Text("Mostrar no Finder o que ficou pronto"))

            Spacer(minLength: 0)

            Text("Solte arquivos ou pastas em qualquer lugar da janela.")
                .font(.system(size: 12))
                .foregroundStyle(Cores.tintaSecundaria)
                .fixedSize(horizontal: false, vertical: true)
                .padding(10)
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 4)
    }
}

private struct Secao: View {
    let titulo: String
    var body: some View {
        Text(titulo)
            .font(.system(size: 11, weight: .semibold))
            .foregroundStyle(Cores.tintaSecundaria)
            .padding(.horizontal, 10)
            .padding(.top, 14)
            .padding(.bottom, 4)
            .accessibilityAddTraits(.isHeader)
    }
}

private struct LinhaDoLote: View {
    let lote: Lote
    let selecionado: Bool

    var body: some View {
        HStack(spacing: 9) {
            SinalDoPrumo(estado: sinal)
            Text(lote.nome)
                .lineLimit(1)
                .truncationMode(.middle)
            Spacer(minLength: 4)
            Text(verbatim: "\(lote.arquivos.count)")
                .font(Tipos.mono(10))
                .foregroundStyle(Cores.tintaSecundaria)
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 7)
        .background(selecionado ? Cores.selecao : .clear, in: .rect(cornerRadius: 7))
        .contentShape(.rect)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(selecionado ? [.isSelected, .isButton] : .isButton)
    }

    private var sinal: SinalDoPrumo.Estado {
        switch lote.etapa {
        case .chegada, .fila: .trabalhando
        case .raioX: lote.paraConverter.isEmpty ? .noPrumo : .fora
        case .entrega: lote.falhas.isEmpty ? .noPrumo : .falhou
        }
    }
}
