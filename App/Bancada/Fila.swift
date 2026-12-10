import Motor
import Regras
import SwiftUI

/// A fila em andamento: o que já ficou pronto, o que está rodando e o que espera.
struct FilaDoLote: View {
    let lote: Lote

    var body: some View {
        let naFila = lote.arquivos.filter { $0.estado != .lido && $0.estado != .lendo }
        let feitos = naFila.filter { arquivo in
            switch arquivo.estado {
            case .pronto, .falhou: true
            default: false
            }
        }.count
        // Só os que entraram na fila sem conversão, copiados como estão; os de outro tipo, que o
        // raio-x deixou de fora, não contam.
        let intactos = naFila.filter { !lote.convertidos.contains($0.id) }.count
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .firstTextBaseline, spacing: 12) {
                Text(Textos.convertendo(feitos: feitos, total: naFila.count, .doApp))
                    .font(Tipos.titulo(26))
                    .contentTransition(.numericText())
                Spacer()
                Button("Parar") { lote.cancelar() }
                    .buttonStyle(BotaoSecundario())
                    .help(Text("Os que ainda não começaram ficam como estão, e um vídeo pela metade é descartado."))
            }
            Text(Textos.filaDetalhe(intactos: intactos, originais: lote.originais, .doApp))
                .foregroundStyle(Cores.tintaSecundaria)
            // Vídeo em andamento conta pela fração que já foi.
            let parcial = naFila.reduce(0.0) { $0 + ($1.estado == .trabalhando ? ($1.progresso ?? 0) : 0) }
            ProgressView(value: Double(feitos) + parcial, total: Double(max(naFila.count, 1)))
                .tint(Cores.latao)
                .padding(.vertical, 4)
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 0) {
                    ForEach(naFila) { arquivo in
                        LinhaDaFila(arquivo: arquivo)
                    }
                }
            }
        }
        .padding(.horizontal, 22)
        .padding(.vertical, 18)
    }
}

private struct LinhaDaFila: View {
    let arquivo: ArquivoNaBancada

    var body: some View {
        HStack(spacing: 12) {
            SinalDoPrumo(estado: sinal)
            Text(arquivo.nome)
                .lineLimit(1)
                .truncationMode(.middle)
            Spacer(minLength: 8)
            Text(estado)
                .foregroundStyle(cor)
                .lineLimit(1)
        }
        .padding(.vertical, 7)
        .padding(.horizontal, 10)
    }

    private var sinal: SinalDoPrumo.Estado {
        switch arquivo.estado {
        case .pronto: .noPrumo
        case .falhou: .falhou
        case .trabalhando: .trabalhando
        default: .depois
        }
    }

    private var estado: String {
        switch arquivo.estado {
        case .pronto(let gravado):
            String(localized: "Pronto") + " · " + Numeros.bytes(gravado.bytes, .doApp)
        case .falhou(let erro): erro.texto(.doApp)
        case .trabalhando:
            if let progresso = arquivo.progresso {
                String(localized: "Convertendo") + " · " + Numeros.inteiro(Int((progresso * 100).rounded()), .doApp) + "%"
            } else {
                String(localized: "Convertendo")
            }
        default: String(localized: "Na fila")
        }
    }

    private var cor: Color {
        switch arquivo.estado {
        case .pronto: Cores.noPrumo
        case .falhou: Cores.fora
        case .trabalhando: Cores.lataoTexto
        default: Cores.tintaSecundaria
        }
    }
}
