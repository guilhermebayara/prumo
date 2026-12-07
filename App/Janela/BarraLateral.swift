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
            Secao(titulo: bancada.ambiente.recorte
                  ? TextosDosAmbientes.em(bancada.ambiente, .doApp)
                  : String(localized: "Na bancada"))
            if bancada.lotesVisiveis.isEmpty {
                Text("Nada ainda")
                    .foregroundStyle(Cores.tintaSecundaria)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 7)
            }
            ForEach(bancada.lotesVisiveis) { lote in
                LinhaDoLote(lote: lote, selecionado: bancada.selecionado == lote.id,
                            mostraAmbiente: !bancada.ambiente.recorte && lote.ambiente.recorte)
                    .onTapGesture { bancada.selecionar(lote) }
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

            Text(verbatim: bancada.ambiente.dica(.doApp))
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
    /// Na Bancada, o lote que nasceu num ambiente mostra o ícone dele.
    let mostraAmbiente: Bool

    var body: some View {
        HStack(spacing: 9) {
            SinalDoPrumo(estado: sinal)
            Text(verbatim: lote.nome)
                .lineLimit(1)
                .truncationMode(.middle)
            Spacer(minLength: 4)
            if mostraAmbiente {
                Image(systemName: lote.ambiente.simbolo)
                    .font(.system(size: 10))
                    .foregroundStyle(Cores.tintaSecundaria)
                    .help(Text(verbatim: lote.ambiente.nome(.doApp)))
            }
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
