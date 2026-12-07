import AppKit
import Motor
import Regras
import SwiftUI

/// O raio-x do lote, agrupado por motivo (docs/briefs/telas.md): o que está fora do prumo e por
/// quê, o que segue intacto e o que fica para depois. Nada mudou no disco ainda.
struct RaioXDoLote: View {
    let lote: Lote
    @State private var abertos: Set<GrupoDoRaioX> = []

    var body: some View {
        let grupos = lote.grupos
        let fora = lote.paraConverter.count
        let cabecalho = TextosDoRaioX.cabecalho(fora: fora, total: lote.arquivos.count, .doApp)
        ScrollView {
            VStack(alignment: .leading, spacing: 6) {
                HStack(alignment: .firstTextBaseline, spacing: 12) {
                    Text(cabecalho.titulo)
                        .font(Tipos.titulo(26))
                    Text(cabecalho.detalhe)
                        .foregroundStyle(Cores.tintaSecundaria)
                    Spacer()
                }
                .padding(.bottom, 6)

                if let aviso = Textos.avisoDosOriginais(lote.originais, .doApp) {
                    AvisoDosOriginais(texto: aviso, grave: lote.originais == .sobrescrever)
                }
                if let erro = lote.erro {
                    AvisoDosOriginais(texto: erro.texto(.doApp), grave: true)
                }

                ForEach(grupos) { item in
                    GrupoDoLote(
                        lote: lote,
                        grupo: item.grupo,
                        arquivos: item.arquivos,
                        aberto: Binding(
                            get: { abertos.contains(item.grupo) },
                            set: { aberto in
                                if aberto { abertos.insert(item.grupo) } else { abertos.remove(item.grupo) }
                            }
                        )
                    )
                }
            }
            .padding(.horizontal, 18)
            .padding(.vertical, 14)
        }
        .onAppear {
            // O primeiro grupo fora do prumo já vem aberto.
            if abertos.isEmpty, let primeiro = grupos.first(where: { $0.grupo.converte }) {
                abertos = [primeiro.grupo]
            }
        }
    }
}

/// Faixa de aviso sobre os originais: latão para a Lixeira, telha para sobrescrever.
struct AvisoDosOriginais: View {
    let texto: String
    let grave: Bool

    var body: some View {
        HStack(alignment: .top, spacing: 10) {
            Image(systemName: grave ? "exclamationmark.triangle" : "trash")
                .foregroundStyle(grave ? Cores.fora : Cores.lataoTexto)
            Text(texto)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
        .background(grave ? Cores.foraFundo : Cores.lataoFundo, in: .rect(cornerRadius: 8))
        .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(grave ? Cores.foraBorda : Cores.lataoBorda))
    }
}

private struct GrupoDoLote: View {
    let lote: Lote
    let grupo: GrupoDoRaioX
    let arquivos: [ArquivoNaBancada]
    @Binding var aberto: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Button { withAnimation(.snappy(duration: 0.2)) { aberto.toggle() } } label: {
                HStack(spacing: 12) {
                    Image(systemName: "chevron.right")
                        .font(.system(size: 10, weight: .semibold))
                        .rotationEffect(.degrees(aberto ? 90 : 0))
                        .foregroundStyle(Cores.tintaSecundaria)
                        .frame(width: 12)
                    SinalDoPrumo(estado: sinal)
                    Text(TextosDoRaioX.titulo(grupo, lote.ajustes, .doApp))
                        .fontWeight(.semibold)
                    Spacer(minLength: 8)
                    Text(TextosDoRaioX.destino(grupo, lote.ajustes, video: lote.ajustesDeVideo, .doApp))
                        .foregroundStyle(Cores.tintaSecundaria)
                        .lineLimit(1)
                    Text(verbatim: "\(arquivos.count)")
                        .font(Tipos.titulo(17))
                        .foregroundStyle(cor)
                        .frame(minWidth: 28, alignment: .trailing)
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 9)
                .background(aberto ? Cores.cartao : .clear, in: .rect(cornerRadius: 9))
                .overlay(RoundedRectangle(cornerRadius: 9).strokeBorder(aberto ? Cores.fioForte : .clear))
                .contentShape(.rect)
            }
            .buttonStyle(.plain)
            .accessibilityAddTraits(aberto ? .isSelected : [])

            if aberto {
                LazyVStack(alignment: .leading, spacing: 0) {
                    ForEach(arquivos) { arquivo in
                        LinhaDoArquivo(lote: lote, arquivo: arquivo)
                    }
                }
                .padding(.leading, 42)
            }
        }
    }

    private var sinal: SinalDoPrumo.Estado {
        switch grupo {
        case .noPrumo: .noPrumo
        case .depois, .outroTipo: .depois
        case .ilegivel: .falhou
        default: .fora
        }
    }

    private var cor: Color {
        switch grupo {
        case .noPrumo: Cores.noPrumo
        case .depois, .ilegivel, .outroTipo: Cores.tintaSecundaria
        default: Cores.fora
        }
    }
}

private struct LinhaDoArquivo: View {
    let lote: Lote
    let arquivo: ArquivoNaBancada

    var body: some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 1) {
                Text(arquivo.nome)
                    .lineLimit(1)
                    .truncationMode(.middle)
                if let texto = fichaEmTexto {
                    Text(verbatim: texto)
                        .font(Tipos.mono(11))
                        .foregroundStyle(Cores.tintaSecundaria)
                }
            }
            Spacer(minLength: 8)
            Text(detalhe)
                .font(.system(size: 12))
                .foregroundStyle(Cores.tintaSecundaria)
                .lineLimit(1)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 7)
        .contextMenu {
            Button("Mostrar no Finder") {
                NSWorkspace.shared.activateFileViewerSelecting([arquivo.url])
            }
        }
    }

    private var fichaEmTexto: String? {
        if let ficha = arquivo.ficha { return ficha.texto(.doApp) + " · " + Numeros.bytes(ficha.bytes, .doApp) }
        if let video = arquivo.video { return video.texto(.doApp) + " · " + Numeros.bytes(video.bytes, .doApp) }
        return nil
    }

    private var detalhe: String {
        let veredito = lote.veredito(arquivo)
        if let fora = TextosDoRaioX.foraDoLote(veredito, .doApp) { return fora }
        return veredito.motivos.map { TextosDoRaioX.motivo($0, .doApp) }.joined(separator: " · ")
    }
}
