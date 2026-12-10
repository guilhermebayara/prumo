import Regras
import SwiftUI

/// O lote acabou de chegar: contagens por tipo e a leitura em andamento. Nada foi alterado.
struct Leitura: View {
    let lote: Lote

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 10) {
                ForEach(contagens, id: \.rotulo) { item in
                    VStack(alignment: .leading, spacing: 2) {
                        Text(verbatim: "\(item.numero)")
                            .font(Tipos.titulo(28))
                            .contentTransition(.numericText())
                        Text(item.rotulo)
                            .foregroundStyle(Cores.tintaSecundaria)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(14)
                    .background(Cores.cartao, in: .rect(cornerRadius: 12))
                }
            }
            HStack(spacing: 8) {
                ProgressView().controlSize(.small)
                Text(Textos.lendo(total: lote.arquivos.count, lidos: lote.lidos, .doApp))
                    .foregroundStyle(Cores.tintaSecundaria)
            }
            Spacer()
        }
        .padding(.horizontal, 22)
        .padding(.vertical, 20)
    }

    private struct Contagem: Hashable {
        let numero: Int
        let rotulo: String
    }

    private var contagens: [Contagem] {
        var lista: [(Int, String)] = [(lote.fotos, String(localized: "fotos"))]
        let videos = lote.arquivos.filter { $0.tipo == .video }.count
        let compactados = lote.arquivos.filter { $0.tipo == .compactado }.count
        let outros = lote.arquivos.filter { $0.tipo == .outro }.count
        if videos > 0 { lista.append((videos, String(localized: "vídeos"))) }
        if compactados > 0 { lista.append((compactados, String(localized: "compactados"))) }
        if outros > 0 { lista.append((outros, String(localized: "outros"))) }
        return lista.map { Contagem(numero: $0.0, rotulo: $0.1) }
    }
}

/// Sugestão de receita depois da leitura: a do último lote, ou a que combina com o que chegou.
struct Sugestao: View {
    let lote: Lote
    let ultima: Receita?

    var body: some View {
        let sugerida = Textos.receitaSugerida(heic: lote.heic, fotos: lote.fotos, videos: lote.videos, ultima: ultima)
        VStack(alignment: .leading, spacing: 2) {
            VStack(alignment: .leading, spacing: 4) {
                Text("SUGESTÃO")
                    .font(Tipos.mono(11))
                    .foregroundStyle(Cores.lataoTexto)
                Text(Textos.sugestao(fotos: lote.fotos, heic: lote.heic, videos: lote.videos, ultima: ultima, .doApp))
                    .fixedSize(horizontal: false, vertical: true)
                    .lineSpacing(2)
            }
            .padding(.horizontal, 10)
            .padding(.top, 10)
            .padding(.bottom, 12)
            Fio(direcao: .horizontal).padding(.bottom, 6)

            ForEach(CatalogoDeReceitas.todas) { receita in
                Button { lote.usar(receita) } label: {
                    HStack(spacing: 10) {
                        PesoDeLatao()
                        VStack(alignment: .leading, spacing: 2) {
                            Text(receita.nome(.doApp)).fontWeight(.medium)
                            Text(receita.ficha(.doApp))
                                .font(Tipos.mono(11))
                                .foregroundStyle(Cores.tintaSecundaria)
                        }
                        Spacer(minLength: 0)
                    }
                    .padding(.horizontal, 10)
                    .padding(.vertical, 8)
                    .background(receita == sugerida ? Cores.selecao : .clear, in: .rect(cornerRadius: 7))
                    .contentShape(.rect)
                }
                .buttonStyle(.plain)
            }

            Fio(direcao: .horizontal).padding(.top, 4)
            Button { lote.usar(nil) } label: {
                Text("Sem receita: só o raio-x, ajusto tudo à mão")
                    .foregroundStyle(Cores.tintaSecundaria)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 6)
                    .contentShape(.rect)
            }
            .buttonStyle(.plain)
        }
        .padding(8)
        .frame(width: 360)
        .background(Cores.painel, in: .rect(cornerRadius: 12))
        .overlay(RoundedRectangle(cornerRadius: 12).strokeBorder(Cores.fioForte))
        .shadow(color: .black.opacity(0.35), radius: 20, y: 10)
        .onExitCommand { lote.usar(sugerida) }
    }
}
