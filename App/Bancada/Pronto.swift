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
            if case .pronto = arquivo.estado { return arquivo.ficha?.bytes }
            return nil
        }.reduce(0, +)
        let depois = prontos.map(\.bytes).reduce(0, +)
        let falhas = lote.falhas

        VStack(alignment: .leading, spacing: 18) {
            HStack(alignment: .top, spacing: 16) {
                SinalDoPrumo(estado: falhas.isEmpty ? .noPrumo : .fora)
                    .scaleEffect(1.6)
                    .padding(.top, 8)
                VStack(alignment: .leading, spacing: 8) {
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

            if !falhas.isEmpty {
                // Parar a fila no meio deixa dezenas de falhas: a lista rola dentro de uma altura
                // fixa, para o resumo e os botões não saírem da janela.
                ViewThatFits(in: .vertical) {
                    listaDeFalhas(falhas)
                    ScrollView { listaDeFalhas(falhas) }
                }
                .frame(maxHeight: 360)
                .background(Cores.foraFundo, in: .rect(cornerRadius: 10))
                .overlay(RoundedRectangle(cornerRadius: 10).strokeBorder(Cores.foraBorda))
            }

            HStack(spacing: 10) {
                Button("Mostrar no Finder") { lote.mostrarNoFinder() }
                    .buttonStyle(BotaoDeLatao())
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
                            Text(arquivo.nome).fontWeight(.medium)
                            Text(erro.texto(.doApp)).foregroundStyle(Cores.tintaSecundaria)
                        }
                    }
                }
            }
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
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
