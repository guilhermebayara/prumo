import Motor
import Regras
import SwiftUI

/// O painel de um ambiente: só as seções que a tarefa pede (docs/briefs/ambientes.md). O resto
/// dos ajustes fica na Bancada, a um ⌘1, e o que foi mexido lá aparece avisado aqui.
struct PainelDoRecorte: View {
    @Bindable var lote: Lote
    let bancada: Bancada

    var body: some View {
        let mexidos = lote.ajustadosAMao
        VStack(spacing: 0) {
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    if lote.ambiente == .comprimir {
                        secoesDoComprimir(mexidos)
                    } else if let video = lote.ajustesDeVideo {
                        secaoDoVideo(video, mexidos)
                    } else {
                        secoesDoConverter(mexidos)
                    }
                    SecaoDoPainel(titulo: RotuloDoRecorte.originais.texto(.doApp)) {
                        Text(verbatim: TextosDosAmbientes.originaisNoPainel(lote.originais, .doApp))
                            .font(.system(size: 12))
                            .foregroundStyle(lote.originais == .pastaNova ? Cores.tinta : Cores.fora)
                            .fixedSize(horizontal: false, vertical: true)
                        Menu {
                            Picker(selection: $lote.originais) {
                                Text(verbatim: RotuloDoRecorte.pastaNova.texto(.doApp)).tag(Originais.pastaNova)
                                Text(verbatim: RotuloDoRecorte.lixeira.texto(.doApp)).tag(Originais.lixeira)
                                Text(verbatim: RotuloDoRecorte.sobrescrever.texto(.doApp)).tag(Originais.sobrescrever)
                            } label: { EmptyView() }
                            .pickerStyle(.inline)
                        } label: {
                            Text(verbatim: RotuloDoRecorte.mudar.texto(.doApp))
                                .font(.system(size: 12))
                                .foregroundStyle(Cores.lataoTexto)
                        }
                        .menuStyle(.button)
                        .buttonStyle(.plain)
                        .menuIndicator(.hidden)
                        .fixedSize()
                    }
                }
            }
            Fio(direcao: .horizontal)
            VStack(alignment: .leading, spacing: 6) {
                let fora = lote.ajustesForaDoRecorte
                if !fora.isEmpty {
                    Button {
                        bancada.ir(para: .bancada)
                    } label: {
                        HStack(spacing: 6) {
                            PontoDeLatao()
                            Text(verbatim: TextosDosAmbientes.ajustesNaBancada(fora.count, .doApp))
                        }
                        .font(.system(size: 12))
                        .foregroundStyle(Cores.lataoTexto)
                    }
                    .buttonStyle(.plain)
                }
                Button {
                    bancada.ir(para: .bancada)
                } label: {
                    HStack(spacing: 6) {
                        Text(verbatim: TextosDosAmbientes.todosNaBancada(.doApp))
                        Text(verbatim: "⌘1").font(Tipos.mono(10)).foregroundStyle(Cores.tintaSecundaria)
                    }
                    .font(.system(size: 12))
                    .foregroundStyle(Cores.lataoTexto)
                }
                .buttonStyle(.plain)
            }
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    @ViewBuilder
    private func secoesDoComprimir(_ mexidos: Set<CampoDosAjustes>) -> some View {
        SecaoDoPainel(titulo: RotuloDoRecorte.resultado.texto(.doApp), mexido: mexidos.contains(.qualidade)) {
            Segmentado(opcoes: [
                (RotuloDoRecorte.qualidadeIgual, RotuloDoRecorte.igual.texto(.doApp)),
                (RotuloDoRecorte.qualidadeLeve, RotuloDoRecorte.leve.texto(.doApp)),
            ], escolha: $lote.ajustes.qualidade, larguraTotal: true)
            Explicacao(texto: RotuloDoRecorte.explicaResultado(lote.ajustes.qualidade, formato: lote.ajustes.formato, .doApp))
        }
        SecaoDoPainel(titulo: RotuloDoRecorte.formato.texto(.doApp), mexido: mexidos.contains(.formato)) {
            Segmentado(opcoes: formatosDoComprimir, escolha: $lote.ajustes.formato, larguraTotal: true)
            Explicacao(texto: RotuloDoRecorte.explicaFormato(lote.ajustes.formato, soHEIC: lote.ajustes.soHEIC, .doApp))
        }
        SecaoDoPainel(titulo: RotuloDoRecorte.tamanho.texto(.doApp), mexido: mexidos.contains(.ladoMaximo)) {
            Toggle(isOn: limitarLado) {
                Text(verbatim: RotuloDoRecorte.limitarLado.texto(.doApp))
            }
            .toggleStyle(.switch)
            .tint(Cores.latao)
            .controlSize(.mini)
            if lote.ajustes.ladoMaximo != nil {
                HStack {
                    Text(verbatim: RotuloDoRecorte.ladoMaior.texto(.doApp)).foregroundStyle(Cores.tintaSecundaria)
                    Spacer()
                    Picker(selection: $lote.ajustes.ladoMaximo) {
                        ForEach(lados, id: \.self) { lado in
                            Text(verbatim: "\(Numeros.inteiro(lado, .doApp)) px").tag(Optional(lado))
                        }
                    } label: { EmptyView() }
                    .labelsHidden()
                    .fixedSize()
                }
            }
        }
        secaoDosMetadados(mexidos)
    }

    @ViewBuilder
    private func secoesDoConverter(_ mexidos: Set<CampoDosAjustes>) -> some View {
        SecaoDoPainel(titulo: RotuloDoRecorte.imagem.texto(.doApp), mexido: mexidos.contains(.formato)) {
            Segmentado(opcoes: formatosDoConverter, escolha: $lote.ajustes.formato, larguraTotal: true)
            Explicacao(texto: RotuloDoRecorte.explicaFormato(lote.ajustes.formato, soHEIC: lote.ajustes.soHEIC, .doApp))
            HStack(spacing: 8) {
                Text(verbatim: RotuloDoRecorte.qualidade.texto(.doApp)).foregroundStyle(Cores.tintaSecundaria)
                if mexidos.contains(.qualidade) { PontoDeLatao() }
                Spacer()
                Slider(value: qualidade, in: 50...100, step: 1)
                    .frame(width: 110)
                    .tint(Cores.latao)
                Text(verbatim: "\(lote.ajustes.qualidade)")
                    .font(Tipos.mono(11))
                    .frame(width: 24, alignment: .trailing)
            }
            .disabled(!(lote.ajustes.formato?.comPerda ?? true))
        }
        secaoDosMetadados(mexidos)
    }

    private func secaoDoVideo(_ video: AjustesDeVideo, _ mexidos: Set<CampoDosAjustes>) -> some View {
        SecaoDoPainel(titulo: RotuloDoRecorte.video.texto(.doApp), mexido: mexidos.contains(.codecDoVideo)) {
            Segmentado(opcoes: CodecDeVideo.allCases.map { ($0, $0.nome) }, escolha: codecDoVideo, larguraTotal: true)
            Explicacao(texto: RotuloDoRecorte.explicaVideo(video, .doApp))
            HStack(spacing: 8) {
                Text(verbatim: RotuloDoRecorte.qualidade.texto(.doApp)).foregroundStyle(Cores.tintaSecundaria)
                if mexidos.contains(.qualidadeDoVideo) { PontoDeLatao() }
                Spacer()
                Slider(value: qualidadeDoVideo, in: 50...100, step: 1)
                    .frame(width: 110)
                    .tint(Cores.latao)
                Text(verbatim: "\(video.qualidade)")
                    .font(Tipos.mono(11))
                    .frame(width: 24, alignment: .trailing)
            }
        }
    }

    private var codecDoVideo: Binding<CodecDeVideo> {
        Binding(get: { lote.ajustesDeVideo?.codec ?? .h264 }, set: { lote.ajustesDeVideo?.codec = $0 })
    }

    private var qualidadeDoVideo: Binding<Double> {
        Binding(get: { Double(lote.ajustesDeVideo?.qualidade ?? 70) },
                set: { lote.ajustesDeVideo?.qualidade = Int($0.rounded()) })
    }

    private func secaoDosMetadados(_ mexidos: Set<CampoDosAjustes>) -> some View {
        SecaoDoPainel(titulo: RotuloDoRecorte.metadados.texto(.doApp), mexido: mexidos.contains(.metadados)) {
            HStack {
                Text(verbatim: RotuloDoRecorte.localizacaoECamera.texto(.doApp)).foregroundStyle(Cores.tintaSecundaria)
                Spacer()
                Segmentado(opcoes: [
                    (Metadados.manter, RotuloDoRecorte.manter.texto(.doApp)),
                    (.remover, RotuloDoRecorte.remover.texto(.doApp)),
                ], escolha: $lote.ajustes.metadados)
            }
        }
    }

    private var formatosDoComprimir: [(FormatoDeImagem?, String)] {
        var opcoes: [(FormatoDeImagem?, String)] = [(nil, RotuloDoRecorte.manter.texto(.doApp))]
        for formato in [FormatoDeImagem.jpeg, .heic, .webp] where lote.gravaveis.contains(formato) {
            opcoes.append((formato, formato.nome))
        }
        return opcoes
    }

    private var formatosDoConverter: [(FormatoDeImagem?, String)] {
        FormatoDeImagem.saidas.filter { lote.gravaveis.contains($0) }.map { (Optional($0), $0.nome) }
    }

    private var lados: [Int] {
        var lista = AjustesDeImagem.ladosOferecidos
        if let atual = lote.ajustes.ladoMaximo, !lista.contains(atual) { lista.append(atual) }
        return lista.sorted(by: >)
    }

    private var limitarLado: Binding<Bool> {
        Binding(get: { lote.ajustes.ladoMaximo != nil },
                set: { lote.ajustes.ladoMaximo = $0 ? (lote.receita?.ajustes.ladoMaximo ?? 2400) : nil })
    }

    private var qualidade: Binding<Double> {
        Binding(get: { Double(lote.ajustes.qualidade) }, set: { lote.ajustes.qualidade = Int($0.rounded()) })
    }
}

/// Uma seção do painel, com o título pequeno e o fio embaixo.
struct SecaoDoPainel<Conteudo: View>: View {
    let titulo: String
    var mexido = false
    @ViewBuilder var conteudo: Conteudo

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 6) {
                Text(verbatim: titulo)
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(Cores.tintaSecundaria)
                    .accessibilityAddTraits(.isHeader)
                if mexido { PontoDeLatao() }
            }
            conteudo
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .overlay(alignment: .bottom) { Fio(direcao: .horizontal) }
    }
}

private struct Explicacao: View {
    let texto: String
    var body: some View {
        Text(verbatim: texto)
            .font(.system(size: 12))
            .foregroundStyle(Cores.tintaSecundaria)
            .fixedSize(horizontal: false, vertical: true)
    }
}
