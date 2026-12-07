import Regras
import SwiftUI

/// O trilho de ambientes (docs/briefs/ambientes.md): coluna fina de ícones à esquerda da barra
/// lateral, num tom mais escuro e sem texto. A Bancada fica separada dos ambientes por um fio, e
/// as receitas favoritas, com a sigla em latão, por outro. Soltar arquivos num ícone faz o lote
/// nascer naquele ambiente; soltar numa favorita já põe na fila. Durante o arrasto o trilho mostra
/// os nomes.
struct Trilho: View {
    let bancada: Bancada
    /// A janela inteira está recebendo um arrasto: o trilho mostra os nomes.
    let arrastando: Bool
    /// As peças do trilho que estão recebendo o arrasto agora.
    @Binding var alvos: Set<String>

    var body: some View {
        VStack(spacing: 8) {
            ForEach(Ambiente.noTrilho, id: \.self) { ambiente in
                PecaDoAmbiente(bancada: bancada, ambiente: ambiente, arrastando: arrastando, alvos: $alvos)
                if ambiente == .bancada {
                    Fio(direcao: .horizontal).frame(width: 24).padding(.vertical, 4)
                }
            }
            if !bancada.favoritas.isEmpty {
                Fio(direcao: .horizontal).frame(width: 24).padding(.vertical, 4)
                ForEach(bancada.favoritas) { receita in
                    PecaDaFavorita(bancada: bancada, receita: receita, arrastando: arrastando, alvos: $alvos)
                }
            }
            Spacer(minLength: 0)
        }
        .padding(.top, 10)
        .frame(width: Medidas.larguraDoTrilho)
        .frame(maxHeight: .infinity)
        .background(Cores.trilho)
    }
}

private struct PecaDoAmbiente: View {
    let bancada: Bancada
    let ambiente: Ambiente
    let arrastando: Bool
    @Binding var alvos: Set<String>
    private var alvo: Bool { alvos.contains(ambiente.rawValue) }

    var body: some View {
        let escolhido = bancada.ambiente == ambiente
        Button {
            bancada.ir(para: ambiente)
        } label: {
            Image(systemName: ambiente.simbolo)
                .font(.system(size: 15, weight: .regular))
                .foregroundStyle(escolhido ? Cores.lataoTexto : Cores.tintaSecundaria)
                .frame(width: 40, height: 40)
                .background(escolhido ? Cores.selecao : .clear, in: .rect(cornerRadius: 9))
                .overlay {
                    if alvo {
                        RoundedRectangle(cornerRadius: 9).strokeBorder(Cores.latao, lineWidth: 1.5)
                    }
                }
                .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .help(Text(verbatim: "\(ambiente.nome(.doApp)) ⌘\(ambiente.numero)"))
        .accessibilityLabel(Text(verbatim: ambiente.nome(.doApp)))
        .accessibilityAddTraits(escolhido ? .isSelected : [])
        .overlay(alignment: .leading) {
            if arrastando {
                RotuloDoTrilho(texto: alvo ? TextosDosAmbientes.soltarEm(ambiente, .doApp) : ambiente.nome(.doApp),
                               detalhe: "⌘\(ambiente.numero)", destaque: alvo)
                    .offset(x: 52)
            }
        }
        .dropDestination(for: URL.self) { urls, _ in
            bancada.receber(urls, ambiente: ambiente)
            return !urls.isEmpty
        } isTargeted: { dentro in
            if dentro { alvos.insert(ambiente.rawValue) } else { alvos.remove(ambiente.rawValue) }
        }
    }
}

private struct PecaDaFavorita: View {
    let bancada: Bancada
    let receita: Receita
    let arrastando: Bool
    @Binding var alvos: Set<String>
    private var alvo: Bool { alvos.contains("receita." + receita.id) }

    var body: some View {
        Button {
            bancada.abrir(favorita: receita)
        } label: {
            Text(verbatim: receita.sigla)
                .font(Tipos.mono(9, peso: .semibold))
                .foregroundStyle(Cores.lataoTexto)
                .frame(width: 40, height: 40)
                .background(Cores.lataoFundo, in: .rect(cornerRadius: 9))
                .overlay(RoundedRectangle(cornerRadius: 9).strokeBorder(alvo ? Cores.latao : Cores.lataoBorda,
                                                                        lineWidth: alvo ? 1.5 : 1))
                .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .help(Text(verbatim: "\(receita.nome(.doApp)) · \(receita.ambiente.nome(.doApp))"))
        .accessibilityLabel(Text(verbatim: receita.nome(.doApp)))
        .overlay(alignment: .leading) {
            if arrastando {
                RotuloDoTrilho(texto: receita.nome(.doApp), detalhe: TextosDosAmbientes.favorita(.doApp), destaque: alvo)
                    .offset(x: 52)
            }
        }
        .contextMenu {
            Button(TextosDosAmbientes.tirarDasFavoritas(.doApp)) { bancada.alternarFavorita(receita) }
        }
        .dropDestination(for: URL.self) { urls, _ in
            bancada.receber(urls, receita: receita, ambiente: receita.ambiente, rodar: true)
            return !urls.isEmpty
        } isTargeted: { dentro in
            if dentro { alvos.insert("receita." + receita.id) } else { alvos.remove("receita." + receita.id) }
        }
    }
}

/// O nome que aparece ao lado do ícone durante o arrasto.
private struct RotuloDoTrilho: View {
    let texto: String
    let detalhe: String
    let destaque: Bool

    var body: some View {
        HStack(spacing: 6) {
            Text(verbatim: texto)
                .font(.system(size: 13, weight: destaque ? .semibold : .regular))
                .foregroundStyle(destaque ? Cores.lataoTexto : Cores.tinta)
            Text(verbatim: detalhe)
                .font(Tipos.mono(10))
                .foregroundStyle(Cores.tintaSecundaria)
        }
        .fixedSize()
        .padding(.horizontal, 12)
        .frame(height: 30)
        .background(destaque ? Cores.lataoFundo : Cores.cartao, in: .rect(cornerRadius: 7))
        .overlay(RoundedRectangle(cornerRadius: 7).strokeBorder(destaque ? Cores.latao : Cores.fioForte))
        .allowsHitTesting(false)
    }
}
