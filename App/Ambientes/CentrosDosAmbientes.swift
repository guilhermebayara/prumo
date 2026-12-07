import Motor
import Regras
import SwiftUI

/// O centro do Comprimir (artefato, página Ambientes, linha A): o peso antes e o estimado depois,
/// e cada arquivo com o tamanho que vai ter.
struct CentroDoComprimir: View {
    let lote: Lote

    var body: some View {
        let mudam = Set(lote.paraConverter.map(\.id))
        let antes = lote.arquivos.reduce(Int64(0)) { $0 + ($1.bytes ?? 0) }
        let depois = lote.arquivos.reduce(Int64(0)) { soma, arquivo in
            soma + (mudam.contains(arquivo.id) ? (lote.estimado(arquivo) ?? arquivo.bytes ?? 0) : (arquivo.bytes ?? 0))
        }
        VStack(spacing: 0) {
            HStack(alignment: .bottom, spacing: 28) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(verbatim: TextosDosAmbientes.antes(.doApp)).foregroundStyle(Cores.tintaSecundaria)
                    Text(verbatim: Numeros.bytes(antes, .doApp)).font(Tipos.titulo(30))
                }
                Image(systemName: "arrow.right").foregroundStyle(Cores.tintaSecundaria).padding(.bottom, 8)
                VStack(alignment: .leading, spacing: 4) {
                    Text(verbatim: TextosDosAmbientes.depoisEstimado(.doApp)).foregroundStyle(Cores.tintaSecundaria)
                    Text(verbatim: lote.estimativaPronta ? "≈" + Numeros.bytes(depois, .doApp) : "…")
                        .font(Tipos.titulo(30))
                        .foregroundStyle(Cores.noPrumo)
                }
                Spacer()
                VStack(alignment: .trailing, spacing: 4) {
                    Text(verbatim: TextosDosAmbientes.arquivos(lote.arquivos.count, bytes: 0, .doApp))
                    Text(verbatim: RotuloDoRecorte.resumoDosFormatos(lote.arquivos.compactMap { $0.ficha?.formato }, .doApp))
                        .foregroundStyle(Cores.tintaSecundaria)
                }
            }
            .padding(.horizontal, 20)
            .padding(.top, 20)
            .padding(.bottom, 12)

            ScrollView {
                LazyVStack(spacing: 0) {
                    ForEach(lote.arquivos) { arquivo in
                        LinhaDoComprimir(lote: lote, arquivo: arquivo, muda: mudam.contains(arquivo.id))
                    }
                }
                .padding(.horizontal, 20)
            }

            RodapeDoRecorte(lote: lote, mudam: mudam.count)
        }
        .task(id: lote.ajustes) { await lote.estimar() }
    }
}

private struct LinhaDoComprimir: View {
    let lote: Lote
    let arquivo: ArquivoNaBancada
    let muda: Bool

    var body: some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 3) {
                Text(verbatim: arquivo.nome).lineLimit(1).truncationMode(.middle)
                if let ficha = arquivo.ficha {
                    Text(verbatim: RotuloDoRecorte.destino(ficha, ajustes: lote.ajustes, muda: muda, .doApp))
                        .font(Tipos.mono(10))
                        .foregroundStyle(muda ? Cores.tintaSecundaria : Cores.noPrumo)
                }
            }
            Spacer(minLength: 12)
            if let bytes = arquivo.bytes {
                Text(verbatim: Numeros.bytes(bytes, .doApp))
                    .font(Tipos.mono(11))
                    .foregroundStyle(Cores.tintaSecundaria)
                if muda {
                    Image(systemName: "arrow.right").font(.system(size: 10)).foregroundStyle(Cores.tintaSecundaria)
                    let estimado = lote.estimado(arquivo)
                    Text(verbatim: estimado.map { "≈" + Numeros.bytes($0, .doApp) } ?? "…")
                        .font(Tipos.mono(11))
                        .frame(width: 78, alignment: .trailing)
                    Text(verbatim: estimado.map { RotuloDoRecorte.reducao(antes: bytes, depois: $0) } ?? "")
                        .font(Tipos.mono(11))
                        .foregroundStyle((estimado ?? 0) > bytes ? Cores.fora : Cores.noPrumo)
                        .frame(width: 44, alignment: .trailing)
                }
            }
        }
        .padding(.vertical, 9)
        .overlay(alignment: .bottom) { Fio(direcao: .horizontal) }
        .accessibilityElement(children: .combine)
    }
}

/// O centro do Converter: um cartão por troca de formato e a lista com o de e o para.
struct CentroDoConverter: View {
    let lote: Lote

    var body: some View {
        let mudam = Set(lote.paraConverter.map(\.id))
        let trocas = trocasDoLote(mudam)
        let seguem = lote.arquivos.count - mudam.count
        VStack(spacing: 0) {
            HStack(spacing: 12) {
                ForEach(trocas.indices, id: \.self) { indice in
                    let troca = trocas[indice]
                    CartaoDaTroca(titulo: troca.video ? TextosDosAmbientes.videos(troca.quantos, .doApp)
                                                      : TextosDosAmbientes.fotos(troca.quantos, .doApp),
                                  de: troca.de, para: troca.para)
                }
                if seguem > 0 {
                    CartaoDaTroca(titulo: TextosDosAmbientes.seguem(seguem, .doApp),
                                  de: nil, para: TextosDosAmbientes.semMudanca(.doApp))
                }
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 20)
            .padding(.top, 20)
            .padding(.bottom, 12)

            ScrollView {
                LazyVStack(spacing: 0) {
                    ForEach(lote.arquivos) { arquivo in
                        LinhaDoConverter(lote: lote, arquivo: arquivo, muda: mudam.contains(arquivo.id))
                    }
                }
                .padding(.horizontal, 20)
            }

            RodapeDoRecorte(lote: lote, mudam: mudam.count)
        }
    }

    private struct Troca {
        let de: String
        let para: String
        let video: Bool
        var quantos: Int
    }

    private func trocasDoLote(_ mudam: Set<ArquivoNaBancada.ID>) -> [Troca] {
        var trocas: [Troca] = []
        for arquivo in lote.arquivos where mudam.contains(arquivo.id) {
            guard let par = LinhaDoConverter.deEPara(lote, arquivo) else { continue }
            let (de, para) = par
            let video = arquivo.video != nil
            if let i = trocas.firstIndex(where: { $0.de == de && $0.para == para && $0.video == video }) {
                trocas[i].quantos += 1
            } else {
                trocas.append(Troca(de: de, para: para, video: video, quantos: 1))
            }
        }
        return trocas.sorted { $0.quantos > $1.quantos }
    }
}

private struct CartaoDaTroca: View {
    let titulo: String
    let de: String?
    let para: String

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(verbatim: titulo).font(Tipos.titulo(20))
            HStack(spacing: 6) {
                if let de { Chip(texto: de, destaque: false) }
                Image(systemName: "arrow.right").font(.system(size: 10)).foregroundStyle(Cores.tintaSecundaria)
                Chip(texto: para, destaque: true)
            }
        }
        .padding(14)
        .frame(minWidth: 170, alignment: .leading)
        .background(Cores.cartao, in: .rect(cornerRadius: 10))
        .overlay(RoundedRectangle(cornerRadius: 10).strokeBorder(Cores.fio))
    }
}

private struct LinhaDoConverter: View {
    let lote: Lote
    let arquivo: ArquivoNaBancada
    let muda: Bool

    var body: some View {
        HStack(spacing: 12) {
            Text(verbatim: arquivo.nome)
                .lineLimit(1)
                .truncationMode(.middle)
                .frame(maxWidth: .infinity, alignment: .leading)
            if let par = Self.deEPara(lote, arquivo), let bytes = arquivo.bytes {
                Chip(texto: par.0, destaque: false)
                    .frame(width: 120, alignment: .leading)
                Image(systemName: "arrow.right").font(.system(size: 10)).foregroundStyle(Cores.tintaSecundaria)
                Group {
                    if muda {
                        Chip(texto: par.1, destaque: true)
                    } else {
                        Chip(texto: TextosDosAmbientes.semMudanca(.doApp), destaque: false)
                    }
                }
                .frame(width: 120, alignment: .leading)
                if let progresso = arquivo.progresso {
                    ProgressView(value: progresso).tint(Cores.latao).frame(width: 64)
                } else {
                    Text(verbatim: Numeros.bytes(bytes, .doApp))
                        .font(Tipos.mono(11))
                        .foregroundStyle(Cores.tintaSecundaria)
                        .frame(width: 64, alignment: .trailing)
                }
            }
        }
        .padding(.vertical, 8)
        .overlay(alignment: .bottom) { Fio(direcao: .horizontal) }
        .accessibilityElement(children: .combine)
    }

    /// O de e o para de um arquivo: formato e qualidade na imagem, codec no vídeo ("HEVC" para
    /// "H.264 · 70"; "MOV" para "MP4" quando só troca o recipiente).
    static func deEPara(_ lote: Lote, _ arquivo: ArquivoNaBancada) -> (String, String)? {
        if let video = arquivo.video {
            let de = NomeDeCodec.video(video.codec)
            guard let ajustes = lote.ajustesDeVideo else { return (de, de) }
            if ComandoDeVideo.soRecipiente(lote.veredito(arquivo).motivos) {
                return (arquivo.url.pathExtension.uppercased(), "MP4")
            }
            return (de, "\(ajustes.codec.nome) · \(ajustes.qualidade)")
        }
        guard let ficha = arquivo.ficha else { return nil }
        let saida = lote.ajustes.formatoDeSaida(para: ficha.formato)
        return (ficha.formato.nome, saida.comPerda ? "\(saida.nome) · \(lote.ajustes.qualidade)" : saida.nome)
    }
}

/// Etiqueta mono: o de em cinza, o para em latão.
private struct Chip: View {
    let texto: String
    let destaque: Bool

    var body: some View {
        Text(verbatim: texto)
            .font(Tipos.mono(10))
            .foregroundStyle(destaque ? Cores.lataoTexto : Cores.tintaSecundaria)
            .padding(.horizontal, 7)
            .frame(height: 20)
            .background(destaque ? Cores.lataoFundo : Cores.controle, in: .rect(cornerRadius: 5))
            .overlay(RoundedRectangle(cornerRadius: 5).strokeBorder(destaque ? Cores.lataoBorda : Cores.fio))
    }
}

/// O rodapé de um ambiente: quantos mudam, o que acontece com os originais e o botão.
private struct RodapeDoRecorte: View {
    let lote: Lote
    let mudam: Int

    var body: some View {
        VStack(spacing: 0) {
            if let erro = lote.erro {
                AvisoDosOriginais(texto: erro.texto(.doApp), grave: true)
                    .padding(.horizontal, 20)
                    .padding(.bottom, 10)
            } else if let aviso = Textos.avisoDosOriginais(lote.originais, .doApp) {
                AvisoDosOriginais(texto: aviso, grave: lote.originais == .sobrescrever)
                    .padding(.horizontal, 20)
                    .padding(.bottom, 10)
            }
            Fio(direcao: .horizontal)
            HStack {
                Text(verbatim: TextosDosAmbientes.vaoMudar(mudam, seguem: lote.arquivos.count - mudam, .doApp)
                     + " · " + TextosDosAmbientes.originaisNoRodape(lote.originais, .doApp))
                    .foregroundStyle(Cores.tintaSecundaria)
                Spacer()
                Button {
                    lote.converter()
                } label: {
                    HStack(spacing: 6) {
                        Text(verbatim: TextosDosAmbientes.botao(lote.ambiente, quantos: mudam, .doApp))
                        Atalho(texto: "⌘↩")
                    }
                }
                .buttonStyle(BotaoDeLatao())
                .disabled(!lote.podeConverter)
            }
            .padding(.horizontal, 20)
            .frame(height: 58)
        }
    }
}

/// O centro de um ambiente sem lote: a porta de soltar.
struct ChegadaDoRecorte: View {
    let ambiente: Ambiente
    @State private var alvo = false

    var body: some View {
        VStack(spacing: 10) {
            Image(systemName: ambiente.simbolo)
                .font(.system(size: 26, weight: .light))
                .foregroundStyle(Cores.lataoTexto)
            Text(verbatim: TextosDosAmbientes.soltarEm(ambiente, .doApp))
                .font(Tipos.titulo(22))
            Text(verbatim: ambiente.dica(.doApp))
                .foregroundStyle(Cores.tintaSecundaria)
            if let receita = ambiente.receitaPadrao {
                HStack(spacing: 6) {
                    PesoDeLatao()
                    Text(verbatim: "\(receita.nome(.doApp)) · \(receita.ficha(.doApp))")
                }
                .font(.system(size: 12))
                .foregroundStyle(Cores.lataoTexto)
                .padding(.top, 4)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .overlay {
            RoundedRectangle(cornerRadius: 12)
                .strokeBorder(Cores.fioForte, style: StrokeStyle(lineWidth: 1.5, dash: [6, 5]))
                .padding(20)
                .allowsHitTesting(false)
        }
    }
}
