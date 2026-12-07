import Regras
import SwiftUI

/// O ambiente encolhido a uma porta de soltar (artefato, página Ambientes, "Menus, Dock e janela
/// pequena"): a receita à vista e os últimos resultados, sempre na frente ao lado do Finder. O que
/// cai aqui vai direto para a fila, com os originais intactos e a saída numa pasta nova ao lado.
struct JanelaPequena: View {
    let ambiente: Ambiente
    let bancada: Bancada
    @State private var alvo = false

    var body: some View {
        let receita = bancada.receita(de: ambiente)
        VStack(alignment: .leading, spacing: 12) {
            VStack(spacing: 6) {
                Image(systemName: ambiente.simbolo)
                    .font(.system(size: 18))
                    .foregroundStyle(Cores.lataoTexto)
                Text(verbatim: TextosDosAmbientes.soltarEm(ambiente, .doApp))
                    .font(.system(size: 13, weight: .semibold))
                Text(verbatim: TextosDosAmbientes.novaPasta(.doApp))
                    .font(.system(size: 12))
                    .foregroundStyle(Cores.tintaSecundaria)
            }
            .frame(maxWidth: .infinity)
            .frame(height: 118)
            .background(alvo ? Cores.lataoFundo : .clear, in: .rect(cornerRadius: 10))
            .overlay(RoundedRectangle(cornerRadius: 10)
                .strokeBorder(alvo ? Cores.latao : Cores.lataoBorda, style: StrokeStyle(lineWidth: 1.5, dash: [6, 4])))
            .dropDestination(for: URL.self) { urls, _ in
                bancada.receber(urls, receita: receita, ambiente: ambiente, rodar: true, mostrar: false)
                return !urls.isEmpty
            } isTargeted: { alvo = $0 }

            Menu {
                ForEach(CatalogoDeReceitas.doAmbiente(ambiente)) { opcao in
                    Button(opcao.nome(.doApp)) { bancada.marcar(opcao, em: ambiente) }
                }
            } label: {
                HStack(spacing: 6) {
                    PesoDeLatao()
                    Text(verbatim: receita.map { "\($0.nome(.doApp)) · \($0.ficha(.doApp))" } ?? TextosDosAmbientes.semReceita(.doApp))
                        .lineLimit(1)
                    Spacer(minLength: 4)
                    Image(systemName: "chevron.down").font(.system(size: 9, weight: .semibold))
                }
                .font(.system(size: 12))
                .foregroundStyle(Cores.lataoTexto)
                .padding(.horizontal, 10)
                .frame(height: 28)
                .background(Cores.lataoFundo, in: .rect(cornerRadius: 7))
                .overlay(RoundedRectangle(cornerRadius: 7).strokeBorder(Cores.lataoBorda))
                .contentShape(.rect)
            }
            .menuStyle(.button)
            .buttonStyle(.plain)
            .menuIndicator(.hidden)

            let prontos = bancada.ultimosProntos(em: ambiente)
            if !prontos.isEmpty {
                VStack(spacing: 0) {
                    ForEach(prontos.indices, id: \.self) { indice in
                        let item = prontos[indice]
                        HStack(spacing: 8) {
                            Rectangle().fill(Cores.noPrumo).frame(width: 2, height: 14)
                            Text(verbatim: item.nome).lineLimit(1).truncationMode(.middle)
                            Spacer(minLength: 6)
                            Text(verbatim: "\(Numeros.bytes(item.antes, .doApp)) → \(Numeros.bytes(item.depois, .doApp))")
                                .font(Tipos.mono(10))
                                .foregroundStyle(Cores.tintaSecundaria)
                        }
                        .padding(.vertical, 6)
                        .overlay(alignment: .bottom) { Fio(direcao: .horizontal) }
                    }
                }
            }

            HStack {
                Button(TextosDosAmbientes.abrirPasta(.doApp)) { bancada.ultimoLote(em: ambiente)?.mostrarNoFinder() }
                    .buttonStyle(.plain)
                    .foregroundStyle(Cores.tintaSecundaria)
                    .disabled(bancada.ultimoLote(em: ambiente)?.etapa != .entrega)
                Spacer()
                Button {
                    bancada.abrirJanelaPrincipal?()
                    bancada.ir(para: ambiente)
                } label: {
                    Text(verbatim: "\(TextosDosAmbientes.abrirEm(ambiente, .doApp)) ⌘\(ambiente.numero)")
                }
                .buttonStyle(.plain)
                .foregroundStyle(Cores.lataoTexto)
            }
            .font(.system(size: 12))
        }
        .padding(14)
        .frame(width: 300)
        .foregroundStyle(Cores.tinta)
        .font(.system(size: 13))
        .background(Cores.fundo)
        .navigationTitle(Text(verbatim: ambiente.nome(.doApp)))
    }
}
