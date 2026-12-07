import AppKit
import Motor
import Regras
import SwiftUI

/// Arquivo avulso, caso de primeira classe (docs/briefs/telas.md): abre direto nos ajustes, com
/// antes e depois. O depois é a saída de verdade, codificada em memória com os ajustes da tela,
/// então o tamanho estimado é o tamanho que vai sair.
struct Avulso: View {
    let lote: Lote
    @State private var modo: Modo = .ladoALado
    @State private var antes: NSImage?
    @State private var depois: NSImage?
    @State private var bytesDepois: Int64?
    @State private var erro: ErroDoPrumo?

    enum Modo: Hashable { case antes, ladoALado, depois }

    var body: some View {
        let arquivo = lote.arquivos[0]
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Segmentado(opcoes: [
                    (Modo.antes, String(localized: "Antes")),
                    (.ladoALado, String(localized: "Lado a lado")),
                    (.depois, String(localized: "Depois")),
                ], escolha: $modo)
                Spacer()
                if let ficha = arquivo.ficha {
                    Text(ficha.texto(.doApp))
                        .font(Tipos.mono(11))
                        .foregroundStyle(Cores.tintaSecundaria)
                }
            }

            HStack(spacing: 12) {
                if modo != .depois {
                    Quadro(imagem: antes, legenda: legendaAntes(arquivo))
                }
                if modo != .antes {
                    Quadro(imagem: depois, legenda: legendaDepois(arquivo), carregando: bytesDepois == nil && erro == nil)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)

            if let aviso = Textos.avisoDosOriginais(lote.originais, .doApp) {
                AvisoDosOriginais(texto: aviso, grave: lote.originais == .sobrescrever)
            }
            HStack(spacing: 18) {
                if let bytesDepois, let ficha = arquivo.ficha {
                    Text(Textos.estimativa(depois: bytesDepois, antes: ficha.bytes, .doApp))
                }
                if let erro {
                    Text(erro.texto(.doApp)).foregroundStyle(Cores.fora)
                }
                if let erroDoLote = lote.erro {
                    Text(erroDoLote.texto(.doApp)).foregroundStyle(Cores.fora)
                }
                Spacer()
            }
            .foregroundStyle(Cores.tintaSecundaria)
        }
        .padding(18)
        .task(id: arquivo.url) {
            let url = arquivo.url
            let imagem = await Task.detached(priority: .userInitiated) { Enviavel(Imagem.miniatura(url, lado: 1600)) }.value
            antes = imagem.valor.map { NSImage(cgImage: $0, size: .zero) }
        }
        .task(id: lote.ajustes) {
            // Espera o controle parar de mexer antes de codificar de novo.
            try? await Task.sleep(for: .milliseconds(250))
            guard !Task.isCancelled, let ficha = arquivo.ficha else { return }
            let url = arquivo.url
            let ajustes = lote.ajustes
            bytesDepois = nil
            erro = nil
            let resultado = await Task.detached(priority: .userInitiated) { () -> Result<Data, ErroDoPrumo> in
                Result { () throws(ErroDoPrumo) -> Data in try Imagem.codificar(url, ficha: ficha, ajustes: ajustes) }
            }.value
            guard !Task.isCancelled else { return }
            switch resultado {
            case .success(let dados):
                bytesDepois = Int64(dados.count)
                let imagem = await Task.detached { Enviavel(Imagem.miniatura(dados, lado: 1600)) }.value
                depois = imagem.valor.map { NSImage(cgImage: $0, size: .zero) }
            case .failure(let falha):
                erro = falha
                depois = nil
            }
        }
    }

    private func legendaAntes(_ arquivo: ArquivoNaBancada) -> String {
        guard let ficha = arquivo.ficha else { return "" }
        return "\(ficha.formato.nome) · \(ficha.largura) × \(ficha.altura) · \(Numeros.bytes(ficha.bytes, .doApp))"
    }

    private func legendaDepois(_ arquivo: ArquivoNaBancada) -> String {
        guard let ficha = arquivo.ficha else { return "" }
        let formato = lote.ajustes.formatoDeSaida(para: ficha.formato)
        let lado = min(ficha.maiorLado, lote.ajustes.ladoMaximo ?? ficha.maiorLado)
        let escala = Double(lado) / Double(max(ficha.maiorLado, 1))
        let largura = Int((Double(ficha.largura) * escala).rounded())
        let altura = Int((Double(ficha.altura) * escala).rounded())
        var partes = [formato.nome, "\(largura) × \(altura)"]
        if formato.comPerda { partes.append("\(lote.ajustes.qualidade)") }
        if let bytesDepois { partes.append(Numeros.bytes(bytesDepois, .doApp)) }
        return partes.joined(separator: " · ")
    }
}

private struct Quadro: View {
    let imagem: NSImage?
    let legenda: String
    var carregando = false

    var body: some View {
        VStack(spacing: 8) {
            ZStack {
                RoundedRectangle(cornerRadius: 10).fill(Cores.cartao)
                if let imagem {
                    Image(nsImage: imagem)
                        .resizable()
                        .interpolation(.high)
                        .scaledToFit()
                        .padding(8)
                        .opacity(carregando ? 0.5 : 1)
                }
                if carregando || imagem == nil {
                    ProgressView().controlSize(.small)
                }
            }
            Text(legenda)
                .font(Tipos.mono(11))
                .foregroundStyle(Cores.tintaSecundaria)
                .lineLimit(1)
        }
    }
}

/// Leva a miniatura (CGImage, imutável) da tarefa em segundo plano para a tela.
private struct Enviavel<Valor>: @unchecked Sendable {
    let valor: Valor
    init(_ valor: Valor) { self.valor = valor }
}
