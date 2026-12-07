import Motor
import Regras
import SwiftUI

/// A janela principal do Prumo (docs/briefs/telas.md e docs/briefs/ambientes.md): o trilho de
/// ambientes, a barra lateral de lugares, o lote no centro com a linha de etapas no topo, e os
/// ajustes à direita enquanto o lote está no raio-x. Num ambiente, centro e painel mostram só o
/// que a tarefa pede. Solte arquivos em qualquer lugar da janela.
struct JanelaDaBancada: View {
    let bancada: Bancada
    @State private var alvoDoSoltar = false
    @State private var alvosNoTrilho: Set<String> = []
    @Environment(\.openWindow) private var abrirJanela

    var body: some View {
        VStack(spacing: 0) {
            LinhaDoTopo(bancada: bancada)
            Fio(direcao: .horizontal)
            HStack(spacing: 0) {
                Trilho(bancada: bancada, arrastando: alvoDoSoltar || !alvosNoTrilho.isEmpty, alvos: $alvosNoTrilho)
                    .zIndex(1)
                Fio()
                BarraLateral(bancada: bancada)
                    .frame(width: Medidas.larguraDaBarraLateral)
                    .background(Cores.barraLateral)
                Fio()
                VStack(spacing: 0) {
                    linhaDeEtapas
                    Fio(direcao: .horizontal)
                    centro
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                }
                if let lote = bancada.lote, lote.etapa == .raioX {
                    Fio()
                    Group {
                        if bancada.ambiente.recorte {
                            PainelDoRecorte(lote: lote, bancada: bancada)
                        } else {
                            PainelDeAjustes(lote: lote)
                        }
                    }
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
        .frame(minWidth: 1160, minHeight: 680)
        .focusedSceneValue(bancada)
        .onAppear {
            bancada.abrirJanelaPequena = { abrirJanela(id: "pequena", value: $0) }
            bancada.abrirJanelaPrincipal = { abrirJanela(id: "bancada") }
        }
    }

    private var linhaDeEtapas: LinhaDeEtapas {
        let etapa = bancada.lote?.etapa ?? .chegada
        if bancada.ambiente.recorte {
            return LinhaDeEtapas(passos: TextosDosAmbientes.passos(bancada.ambiente, .doApp),
                                 atual: TextosDosAmbientes.passo(etapa))
        }
        return LinhaDeEtapas(passos: Etapa.allCases.map { $0.nome(.doApp) },
                             atual: Etapa.allCases.firstIndex(of: etapa) ?? 0)
    }

    @ViewBuilder
    private var centro: some View {
        if let lote = bancada.lote {
            if bancada.ambiente.recorte {
                centro(do: bancada.ambiente, lote: lote)
            } else {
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
            }
        } else if bancada.ambiente.recorte {
            ChegadaDoRecorte(ambiente: bancada.ambiente)
        } else {
            Chegada(bancada: bancada)
        }
    }

    @ViewBuilder
    private func centro(do ambiente: Ambiente, lote: Lote) -> some View {
        switch lote.etapa {
        case .chegada:
            Leitura(lote: lote)
        case .raioX:
            if ambiente == .comprimir {
                CentroDoComprimir(lote: lote)
            } else {
                CentroDoConverter(lote: lote)
            }
        case .fila:
            FilaDoLote(lote: lote)
        case .entrega:
            Pronto(lote: lote, bancada: bancada)
        }
    }
}

/// A linha do topo, de 52 pt: os três botões da janela sobre o trilho e a barra lateral, e o
/// nome do lote com a receita, que abre o menu de receitas. Arrasta a janela.
private struct LinhaDoTopo: View {
    let bancada: Bancada

    var body: some View {
        HStack(spacing: 0) {
            Color.clear
                .frame(width: Medidas.larguraDoTrilho + 1 + Medidas.larguraDaBarraLateral)
                .background(Cores.barraLateral)
            Fio()
            HStack(spacing: 12) {
                if let lote = bancada.lote {
                    Text(verbatim: lote.nome)
                        .font(Tipos.titulo(16))
                        .lineLimit(1)
                        .truncationMode(.middle)
                    MenuDaReceita(lote: lote, bancada: bancada)
                    if !bancada.ambiente.recorte, lote.ambiente.recorte {
                        Button {
                            bancada.ir(para: lote.ambiente)
                        } label: {
                            HStack(spacing: 6) {
                                Image(systemName: lote.ambiente.simbolo).font(.system(size: 10))
                                Text(verbatim: TextosDosAmbientes.veioDe(lote.ambiente, .doApp))
                            }
                            .font(.system(size: 12))
                            .foregroundStyle(Cores.tintaSecundaria)
                            .padding(.horizontal, 10)
                            .frame(height: 26)
                            .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(Cores.fioForte))
                            .contentShape(.rect)
                        }
                        .buttonStyle(.plain)
                    }
                    Spacer(minLength: 12)
                    Text(verbatim: TextosDosAmbientes.arquivos(lote.arquivos.count,
                                                               bytes: lote.arquivos.reduce(0) { $0 + ($1.ficha?.bytes ?? 0) }, .doApp))
                        .foregroundStyle(Cores.tintaSecundaria)
                } else {
                    Text(verbatim: bancada.ambiente.nome(.doApp))
                        .font(Tipos.titulo(16))
                    Spacer(minLength: 12)
                }
            }
            .padding(.horizontal, 16)
        }
        .frame(height: Medidas.linhaDoTopo)
        .arrastaAJanela()
    }
}

/// A receita do lote como objeto de latão; abre o menu das receitas do ambiente.
private struct MenuDaReceita: View {
    let lote: Lote
    let bancada: Bancada

    var body: some View {
        Menu {
            ForEach(CatalogoDeReceitas.doAmbiente(bancada.ambiente)) { receita in
                Button(receita.nome(.doApp)) { lote.usar(receita) }
            }
            if !bancada.ambiente.recorte {
                Button("Sem receita") { lote.usar(nil) }
            }
            if let receita = lote.receita {
                Divider()
                Toggle(TextosDosAmbientes.favoritaNoTrilho(.doApp), isOn: Binding(
                    get: { bancada.ehFavorita(receita) },
                    set: { _ in bancada.alternarFavorita(receita) }
                ))
            }
        } label: {
            HStack(spacing: 6) {
                PesoDeLatao()
                Text(verbatim: lote.receita?.nome(.doApp) ?? TextosDosAmbientes.semReceita(.doApp))
                Image(systemName: "chevron.down").font(.system(size: 9, weight: .semibold))
            }
            .font(.system(size: 12))
            .foregroundStyle(Cores.lataoTexto)
            .padding(.horizontal, 10)
            .frame(height: 26)
            .background(Cores.lataoFundo, in: .rect(cornerRadius: 8))
            .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(Cores.lataoBorda))
            .contentShape(.rect)
        }
        .menuStyle(.button)
        .buttonStyle(.plain)
        .menuIndicator(.hidden)
        .fixedSize()
        .disabled(lote.etapa != .raioX)
    }
}

/// Só indica onde o lote está: Chegada, Raio-x, Fila, Entrega na Bancada; Chegada, o ambiente e
/// Pronto num recorte.
struct LinhaDeEtapas: View {
    let passos: [String]
    let atual: Int

    var body: some View {
        HStack(spacing: 10) {
            ForEach(passos.indices, id: \.self) { indice in
                if indice > 0 {
                    Rectangle().fill(Cores.fioForte).frame(width: 28, height: 1)
                }
                HStack(spacing: 7) {
                    Circle()
                        .fill(indice == atual ? Cores.latao : (indice < atual ? Cores.tintaSecundaria : Cores.fioForte))
                        .frame(width: 8, height: 8)
                    Text(verbatim: passos[indice])
                        .foregroundStyle(indice == atual ? Cores.tinta : Cores.tintaSecundaria)
                }
                .accessibilityElement(children: .combine)
                .accessibilityAddTraits(indice == atual ? .isSelected : [])
            }
        }
        .font(.system(size: 12))
        .frame(maxWidth: .infinity)
        .frame(height: Medidas.linhaDeEtapas)
        .background(Cores.linhaDeEtapas)
    }
}
