import Motor
import Regras
import SwiftUI

/// A janela única do Prumo, a Bancada (docs/briefs/telas.md): barra lateral de lugares à
/// esquerda, o lote no centro com a linha de etapas no topo, e os ajustes completos à direita
/// enquanto o lote está no raio-x. Solte arquivos em qualquer lugar da janela.
struct JanelaDaBancada: View {
    let bancada: Bancada
    @State private var alvoDoSoltar = false

    var body: some View {
        VStack(spacing: 0) {
            LinhaDoTopo(bancada: bancada)
            Fio(direcao: .horizontal)
            HStack(spacing: 0) {
                BarraLateral(bancada: bancada)
                    .frame(width: Medidas.larguraDaBarraLateral)
                    .background(Cores.barraLateral)
                Fio()
                VStack(spacing: 0) {
                    LinhaDeEtapas(etapa: bancada.lote?.etapa ?? .chegada)
                    Fio(direcao: .horizontal)
                    centro
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                }
                if let lote = bancada.lote, lote.etapa == .raioX {
                    Fio()
                    PainelDeAjustes(lote: lote)
                        .frame(width: Medidas.larguraDoPainel)
                        .background(Cores.painel)
                }
            }
        }
        .foregroundStyle(Cores.tinta)
        .font(.system(size: 13))
        .background(Cores.fundo)
        .background(MolduraDaJanela())
        .ignoresSafeArea()
        .overlay {
            if alvoDoSoltar {
                RoundedRectangle(cornerRadius: 12)
                    .strokeBorder(Cores.latao, style: StrokeStyle(lineWidth: 2, dash: [6, 4]))
                    .padding(6)
                    .allowsHitTesting(false)
            }
        }
        .dropDestination(for: URL.self) { urls, _ in
            bancada.receber(urls)
            return !urls.isEmpty
        } isTargeted: { alvoDoSoltar = $0 }
        .frame(minWidth: 1100, minHeight: 680)
        .focusedSceneValue(bancada)
    }

    @ViewBuilder
    private var centro: some View {
        if let lote = bancada.lote {
            switch lote.etapa {
            case .chegada:
                Leitura(lote: lote)
            case .raioX:
                if lote.avulso {
                    Avulso(lote: lote)
                } else {
                    RaioXDoLote(lote: lote)
                        .overlay(alignment: .top) {
                            if lote.sugestaoAberta {
                                Sugestao(lote: lote, ultima: bancada.ultimaReceita)
                                    .padding(.top, 40)
                            }
                        }
                }
            case .fila:
                FilaDoLote(lote: lote)
            case .entrega:
                Pronto(lote: lote, bancada: bancada)
            }
        } else {
            Chegada(bancada: bancada)
        }
    }
}

/// A linha do topo, de 52 pt: os três botões da janela sobre a barra lateral e a marca do Prumo
/// com o nome do lote. Arrasta a janela.
private struct LinhaDoTopo: View {
    let bancada: Bancada

    var body: some View {
        HStack(spacing: 0) {
            Color.clear
                .frame(width: Medidas.larguraDaBarraLateral)
                .background(Cores.barraLateral)
            Fio()
            HStack(spacing: 12) {
                Text(verbatim: "Prumo")
                    .font(Tipos.titulo(16))
                if let lote = bancada.lote {
                    Text(lote.nome)
                        .font(.system(size: 13, weight: .semibold))
                        .lineLimit(1)
                        .truncationMode(.middle)
                    if let receita = lote.receita {
                        HStack(spacing: 6) {
                            PesoDeLatao()
                            Text(receita.nome(.doApp))
                        }
                        .font(.system(size: 12))
                        .foregroundStyle(Cores.lataoTexto)
                        .padding(.horizontal, 10)
                        .frame(height: 26)
                        .background(Cores.lataoFundo, in: .rect(cornerRadius: 8))
                        .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(Cores.lataoBorda))
                    }
                }
                Spacer(minLength: 12)
                if bancada.lote == nil {
                    Text("Bancada vazia")
                        .foregroundStyle(Cores.tintaSecundaria)
                }
            }
            .padding(.horizontal, 16)
        }
        .frame(height: Medidas.linhaDoTopo)
        .arrastaAJanela()
    }
}

/// Só indica onde o lote está: Chegada, Raio-x, Fila, Entrega.
struct LinhaDeEtapas: View {
    let etapa: Etapa

    var body: some View {
        HStack(spacing: 10) {
            ForEach(Etapa.allCases, id: \.self) { e in
                if e != .chegada {
                    Rectangle().fill(Cores.fioForte).frame(width: 28, height: 1)
                }
                HStack(spacing: 7) {
                    Circle()
                        .fill(e == etapa ? Cores.latao : (e < etapa ? Cores.tintaSecundaria : Cores.fioForte))
                        .frame(width: 8, height: 8)
                    Text(e.nome(.doApp))
                        .foregroundStyle(e == etapa ? Cores.tinta : Cores.tintaSecundaria)
                }
                .accessibilityElement(children: .combine)
                .accessibilityAddTraits(e == etapa ? .isSelected : [])
            }
        }
        .font(.system(size: 12))
        .frame(maxWidth: .infinity)
        .frame(height: Medidas.linhaDeEtapas)
        .background(Cores.linhaDeEtapas)
    }
}
