import Motor
import Regras
import SwiftUI

/// O lote pronto: o resumo em uma frase, o que aconteceu com os originais e o que deu problema.
struct Pronto: View {
    let lote: Lote
    let bancada: Bancada

    var body: some View {
        let prontos = lote.prontos
        let convertidos = lote.arquivos.filter { arquivo in
            guard case .pronto = arquivo.estado else { return false }
            return lote.convertidos.contains(arquivo.id)
        }.count
        let antes = lote.arquivos.compactMap { arquivo -> Int64? in
            if case .pronto = arquivo.estado { return arquivo.bytes }
            return nil
        }.reduce(0, +)
        let depois = prontos.map(\.bytes).reduce(0, +)
        let falhas = lote.falhas
        let deFora = lote.arquivos.filter { $0.estado == .lido }

        VStack(alignment: .leading, spacing: 18) {
            HStack(alignment: .top, spacing: 16) {
                SinalDoPrumo(estado: falhas.isEmpty ? .noPrumo : .fora)
                    .scaleEffect(1.6)
                    .padding(.top, 8)
                VStack(alignment: .leading, spacing: 8) {
                    if prontos.isEmpty && !falhas.isEmpty {
                        // Parar antes do primeiro pronto: nada saiu, e a pasta nova está vazia.
                        Text(verbatim: Idioma.doApp.texto("Nada ficou pronto.", "Nothing was finished."))
                            .font(Tipos.titulo(30))
                        Text(verbatim: Idioma.doApp.texto("Os originais ficaram como estavam.", "The originals are unchanged."))
                            .foregroundStyle(Cores.tintaSecundaria)
                    } else {
                        Text(falhas.isEmpty ? String(localized: "Tudo no prumo.") : String(localized: "Quase tudo no prumo."))
                            .font(Tipos.titulo(30))
                        Text(Textos.pronto(arquivos: prontos.count, antes: antes, depois: depois, .doApp))
                        Text(Textos.contagemPronto(convertidos: convertidos, intactos: intactos(prontos), falhas: falhas.count, .doApp))
                            .foregroundStyle(Cores.tintaSecundaria)
                        Text(Textos.originaisNoFim(lote.originais, naLixeira: naLixeira(prontos), sobrescritos: sobrescritos(prontos),
                                                   pasta: lote.pastaNova?.lastPathComponent, .doApp))
                            .foregroundStyle(Cores.tintaSecundaria)
                    }
                }
            }

            // Parar a fila no meio deixa dezenas de falhas: cada caixa cresce com o conteúdo até uma
            // altura e daí rola, para o resumo e os botões não saírem da janela. O que só ficou de
            // fora no raio-x não é falha, então vai numa caixa neutra.
            if !falhas.isEmpty {
                CaixaQueRola(alturaMaxima: deFora.isEmpty ? 360 : 240) { listaDeFalhas(falhas) }
                    .background(Cores.foraFundo, in: .rect(cornerRadius: 10))
                    .overlay(RoundedRectangle(cornerRadius: 10).strokeBorder(Cores.foraBorda))
            }
            if !deFora.isEmpty {
                CaixaQueRola(alturaMaxima: falhas.isEmpty ? 360 : 120) { listaDeFora(deFora) }
                    .background(Cores.cartao, in: .rect(cornerRadius: 10))
                    .overlay(RoundedRectangle(cornerRadius: 10).strokeBorder(Cores.fio))
            }

            HStack(spacing: 10) {
                // Sem nada pronto não há o que mostrar: a pasta nova vazia já saiu.
                if !prontos.isEmpty {
                    Button("Mostrar no Finder") { lote.mostrarNoFinder() }
                        .buttonStyle(BotaoDeLatao())
                }
                Button("Tirar da bancada") { bancada.tirar(lote) }
                    .buttonStyle(BotaoSecundario())
            }
            Spacer()
        }
        .padding(.horizontal, 28)
        .padding(.vertical, 26)
        .frame(maxWidth: 720, alignment: .leading)
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func listaDeFalhas(_ falhas: [ArquivoNaBancada]) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            ForEach(falhas) { arquivo in
                if case .falhou(let erro) = arquivo.estado {
                    HStack(alignment: .top, spacing: 8) {
                        SinalDoPrumo(estado: .falhou)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(verbatim: nomeNaEntrega(arquivo)).fontWeight(.medium)
                            Text(erro.texto(.doApp)).foregroundStyle(Cores.tintaSecundaria)
                        }
                    }
                }
            }
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func listaDeFora(_ deFora: [ArquivoNaBancada]) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(verbatim: Idioma.doApp.texto("Ficaram fora no raio-x", "Skipped during inspection")).fontWeight(.medium)
            ForEach(deFora) { arquivo in
                VStack(alignment: .leading, spacing: 2) {
                    Text(verbatim: nomeNaEntrega(arquivo))
                    if let motivo = TextosDoRaioX.foraDoLote(lote.veredito(arquivo), .doApp) {
                        Text(verbatim: motivo).foregroundStyle(Cores.tintaSecundaria)
                    }
                }
            }
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func nomeNaEntrega(_ arquivo: ArquivoNaBancada) -> String {
        let homonimo = lote.arquivos.contains { $0.id != arquivo.id && $0.nome == arquivo.nome }
        return homonimo ? arquivo.url.path : arquivo.nome
    }

    /// Prontos que não passaram pela conversão: seguem como estavam.
    private func intactos(_ prontos: [Gravado]) -> Int {
        lote.arquivos.filter { arquivo in
            guard case .pronto = arquivo.estado else { return false }
            return !lote.convertidos.contains(arquivo.id)
        }.count
    }

    private func naLixeira(_ prontos: [Gravado]) -> Int {
        prontos.filter { if case .naLixeira = $0.original { return true } else { return false } }.count
    }

    private func sobrescritos(_ prontos: [Gravado]) -> Int {
        prontos.filter { $0.original == .sobrescrito }.count
    }
}

/// Uma caixa da altura do conteúdo, até `alturaMaxima`; passando disso, rola por dentro.
private struct CaixaQueRola<Conteudo: View>: View {
    let alturaMaxima: CGFloat
    @ViewBuilder let conteudo: Conteudo
    @State private var altura: CGFloat = 0

    var body: some View {
        ScrollView {
            conteudo.onGeometryChange(for: CGFloat.self) { $0.size.height } action: { altura = $0 }
        }
        .scrollBounceBehavior(.basedOnSize)
        .frame(height: min(max(altura, 1), alturaMaxima))
    }
}
