import Motor
import Regras
import SwiftUI

/// Os ajustes completos do lote, à direita (docs/briefs/telas.md). Começam iguais aos da receita;
/// o que mudar aqui vale só para este lote e ganha o ponto de latão.
struct PainelDeAjustes: View {
    @Bindable var lote: Lote

    var body: some View {
        let mexidos = lote.ajustadosAMao
        VStack(alignment: .leading, spacing: 12) {
            // Receita
            VStack(alignment: .leading, spacing: 6) {
                (lote.avulso ? Text("ARQUIVO AVULSO") : Text("LOTE"))
                    .font(Tipos.mono(11))
                    .foregroundStyle(Cores.tintaSecundaria)
                Menu {
                    ForEach(CatalogoDeReceitas.todas) { receita in
                        Button(receita.nome(.doApp)) { lote.usar(receita) }
                    }
                    Divider()
                    Button("Sem receita") { lote.usar(nil) }
                } label: {
                    HStack(spacing: 8) {
                        PesoDeLatao()
                        Text(lote.receita?.nome(.doApp) ?? String(localized: "Sem receita"))
                            .font(Tipos.titulo(18))
                    }
                }
                .menuStyle(.button)
                .buttonStyle(.plain)
                .fixedSize()
                if !mexidos.isEmpty {
                    HStack(spacing: 6) {
                        PontoDeLatao()
                        Text(Textos.ajustesSeus(mexidos.count, .doApp))
                            .font(.system(size: 12))
                            .foregroundStyle(Cores.lataoTexto)
                        Button("Voltar à receita") { lote.usar(lote.receita) }
                            .buttonStyle(.link)
                            .font(.system(size: 12))
                    }
                }
            }

            ScrollView {
                VStack(alignment: .leading, spacing: 10) {
                    if let video = lote.ajustesDeVideo {
                        secoesDoVideo(video, mexidos)
                    } else {
                        secoesDaImagem(mexidos)
                    }

                    Titulo(texto: String(localized: "ORIGINAIS"))
                    Picker(selection: $lote.originais) {
                        Text("Pasta nova ao lado do lote").tag(Originais.pastaNova)
                        Text("Mover para a Lixeira").tag(Originais.lixeira)
                        Text("Sobrescrever").tag(Originais.sobrescrever)
                    } label: { EmptyView() }
                    .pickerStyle(.radioGroup)
                    .labelsHidden()
                    Text(explicacaoDosOriginais)
                        .font(.system(size: 12))
                        .foregroundStyle(lote.originais == .sobrescrever ? Cores.fora : Cores.tintaSecundaria)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(.vertical, 4)
            }

            HStack(alignment: .top, spacing: 6) {
                PontoDeLatao().padding(.top, 5)
                Text("Ponto de latão: ajuste feito à mão, que vale só para este lote e não mexe na receita.")
                    .font(.system(size: 12))
                    .foregroundStyle(Cores.tintaSecundaria)
                    .fixedSize(horizontal: false, vertical: true)
            }

            HStack {
                Spacer()
                Button {
                    lote.converter()
                } label: {
                    HStack(spacing: 6) {
                        Text(TextosDoRaioX.botaoConverter(lote.paraConverter.count, .doApp))
                        Atalho(texto: "⌘↩")
                    }
                }
                .buttonStyle(BotaoDeLatao())
                .disabled(!lote.podeConverter)
                .help(Text("Converter (⌘↩, no menu Lote)"))
            }
        }
        .padding(16)
    }

    private var qualidade: Binding<Double> {
        Binding(get: { Double(lote.ajustes.qualidade) }, set: { lote.ajustes.qualidade = Int($0.rounded()) })
    }

    /// A qualidade só vale quando a saída tem perda (JPEG, HEIC, WebP).
    private var qualidadeVale: Bool {
        guard let formato = lote.ajustes.formato else { return true }
        return formato.comPerda
    }

    @ViewBuilder
    private func secoesDaImagem(_ mexidos: Set<CampoDosAjustes>) -> some View {
        Titulo(texto: String(localized: "FORMATO"))
        Linha(rotulo: String(localized: "Saída"), mexido: mexidos.contains(.formato)) {
            Picker(selection: $lote.ajustes.formato) {
                Text("Manter o de cada arquivo").tag(FormatoDeImagem?.none)
                ForEach(FormatoDeImagem.saidas, id: \.self) { formato in
                    Text(verbatim: formato.nome)
                        .tag(Optional(formato))
                        .selectionDisabled(!lote.gravaveis.contains(formato))
                }
            } label: { EmptyView() }
            .labelsHidden()
            .fixedSize()
        }
        if lote.ajustes.soHEIC {
            Text("Esta receita só muda o formato de fotos HEIC.")
                .font(.system(size: 12))
                .foregroundStyle(Cores.tintaSecundaria)
        }

        Titulo(texto: String(localized: "QUALIDADE"))
        Linha(rotulo: String(localized: "Qualidade"), mexido: mexidos.contains(.qualidade)) {
            HStack(spacing: 8) {
                Slider(value: qualidade, in: 50...100, step: 1)
                    .frame(width: 120)
                    .tint(Cores.latao)
                Text(verbatim: "\(lote.ajustes.qualidade)")
                    .font(Tipos.mono(11))
                    .foregroundStyle(Cores.lataoTexto)
                    .frame(width: 24, alignment: .trailing)
            }
        }
        .disabled(!qualidadeVale)
        .opacity(qualidadeVale ? 1 : 0.5)

        Titulo(texto: String(localized: "TAMANHO"))
        Linha(rotulo: String(localized: "Maior lado"), mexido: mexidos.contains(.ladoMaximo)) {
            Picker(selection: $lote.ajustes.ladoMaximo) {
                Text("Manter").tag(Int?.none)
                ForEach(AjustesDeImagem.ladosOferecidos, id: \.self) { lado in
                    Text(verbatim: "\(Numeros.inteiro(lado, .doApp)) px").tag(Optional(lado))
                }
            } label: { EmptyView() }
            .labelsHidden()
            .fixedSize()
        }

        Titulo(texto: String(localized: "METADADOS"))
        Linha(rotulo: String(localized: "Localização e câmera"), mexido: mexidos.contains(.metadados)) {
            Segmentado(opcoes: [
                (Metadados.manter, String(localized: "Manter")),
                (.remover, String(localized: "Remover")),
            ], escolha: $lote.ajustes.metadados)
        }
    }

    @ViewBuilder
    private func secoesDoVideo(_ video: AjustesDeVideo, _ mexidos: Set<CampoDosAjustes>) -> some View {
        Titulo(texto: RotuloDoRecorte.video.texto(.doApp).uppercased())
        Linha(rotulo: RotuloDoRecorte.codec.texto(.doApp), mexido: mexidos.contains(.codecDoVideo)) {
            Segmentado(opcoes: CodecDeVideo.allCases.map { ($0, $0.nome) },
                       escolha: Binding(get: { lote.ajustesDeVideo?.codec ?? .h264 },
                                        set: { lote.ajustesDeVideo?.codec = $0 }))
        }
        Linha(rotulo: String(localized: "Qualidade"), mexido: mexidos.contains(.qualidadeDoVideo)) {
            HStack(spacing: 8) {
                Slider(value: Binding(get: { Double(lote.ajustesDeVideo?.qualidade ?? 70) },
                                      set: { lote.ajustesDeVideo?.qualidade = Int($0.rounded()) }),
                       in: 50...100, step: 1)
                    .frame(width: 120)
                    .tint(Cores.latao)
                Text(verbatim: "\(video.qualidade)")
                    .font(Tipos.mono(11))
                    .foregroundStyle(Cores.lataoTexto)
                    .frame(width: 24, alignment: .trailing)
            }
        }
        Text(verbatim: RotuloDoRecorte.explicaVideo(video, .doApp))
            .font(.system(size: 12))
            .foregroundStyle(Cores.tintaSecundaria)
            .fixedSize(horizontal: false, vertical: true)
    }

    private var explicacaoDosOriginais: String {
        switch lote.originais {
        case .pastaNova:
            String(localized: "Os originais não mudam. A saída vai para uma pasta nova, Prontos, ao lado do lote.")
        case .lixeira:
            String(localized: "A saída fica ao lado do original, que vai para a Lixeira depois que a saída for conferida.")
        case .sobrescrever:
            String(localized: "A saída toma o lugar do original e não tem volta. Quando o formato muda, o original vai para a Lixeira.")
        }
    }
}

private struct Titulo: View {
    let texto: String
    var body: some View {
        Text(texto)
            .font(Tipos.mono(11))
            .foregroundStyle(Cores.tintaSecundaria)
            .padding(.top, 6)
            .accessibilityAddTraits(.isHeader)
    }
}

private struct Linha<Controle: View>: View {
    let rotulo: String
    let mexido: Bool
    @ViewBuilder var controle: Controle

    var body: some View {
        HStack(spacing: 8) {
            HStack(spacing: 6) {
                Text(rotulo)
                    .foregroundStyle(Cores.tintaSecundaria)
                if mexido { PontoDeLatao() }
            }
            Spacer(minLength: 8)
            controle
        }
        .frame(minHeight: 28)
    }
}
