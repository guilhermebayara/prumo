// Testes das regras do Prumo: raio-x, nomes de saída, números e textos nos dois idiomas.
import Regras
import Testing

private func ficha(_ formato: FormatoDeImagem, _ largura: Int, _ altura: Int,
                   metadados: Bool = false, gps: Bool = false) -> FichaDeImagem {
    FichaDeImagem(formato: formato, largura: largura, altura: altura, bytes: 1_000_000,
                  temMetadados: metadados || gps, temGPS: gps)
}

@Suite("Raio-x")
struct RaioXTestes {
    let memorias = CatalogoDeReceitas.memorias.ajustes
    let bsurda = CatalogoDeReceitas.bsurda.ajustes
    let heic = CatalogoDeReceitas.heicParaJPEG.ajustes

    @Test("JPEG dentro do limite está no prumo")
    func noPrumo() {
        #expect(RaioX.avaliar(ficha(.jpeg, 2400, 1600), memorias) == .noPrumo)
        #expect(RaioX.avaliar(ficha(.jpeg, 1600, 2400, metadados: true), memorias) == .noPrumo)
    }

    @Test("JPEG grande fica fora só pelo tamanho")
    func grande() {
        #expect(RaioX.avaliar(ficha(.jpeg, 4032, 3024), memorias) == .fora([.grande(lado: 4032, limite: 2400)]))
    }

    @Test("HEIC grande: o formato vem primeiro e decide o grupo")
    func heicGrande() {
        let veredito = RaioX.avaliar(ficha(.heic, 4032, 3024), memorias)
        #expect(veredito == .fora([.heic(para: .jpeg), .grande(lado: 4032, limite: 2400)]))
        #expect(veredito.grupo == .heic)
    }

    @Test("Receita que tira metadados pega a foto com GPS")
    func metadados() {
        let veredito = RaioX.avaliar(ficha(.jpeg, 1200, 800, gps: true), bsurda, gravaveis: [.jpeg, .webp])
        #expect(veredito == .fora([.formato(de: .jpeg, para: .webp), .metadados(gps: true)]))
        #expect(veredito.grupo == .formato)
    }

    @Test("WebP já pequeno e sem metadados está no prumo na @bsurda")
    func webpNoPrumo() {
        #expect(RaioX.avaliar(ficha(.webp, 1920, 1080), bsurda, gravaveis: [.webp]) == .noPrumo)
    }

    @Test("HEIC para JPEG só mexe no HEIC")
    func soHEIC() {
        #expect(RaioX.avaliar(ficha(.png, 5000, 5000, gps: true), heic) == .noPrumo)
        #expect(RaioX.avaliar(ficha(.jpeg, 5000, 5000), heic) == .noPrumo)
        #expect(RaioX.avaliar(ficha(.heic, 5000, 5000), heic) == .fora([.heic(para: .jpeg)]))
    }

    @Test("Formato que o Mac não grava fica para depois, sem converter")
    func semSuporte() {
        let veredito = RaioX.avaliar(ficha(.jpeg, 4000, 3000), bsurda, gravaveis: [.jpeg, .png])
        #expect(veredito == .semSuporte(.webp))
        #expect(veredito.grupo == .depois)
        #expect(!veredito.grupo.converte)
    }

    @Test("Sem receita, nada sai do prumo")
    func semReceita() {
        #expect(RaioX.avaliar(ficha(.heic, 8000, 6000, gps: true), .semReceita) == .noPrumo)
    }

    @Test("O que não é imagem")
    func naoImagem() {
        #expect(RaioX.avaliar(ficha(.outro, 10, 10), memorias) == .ilegivel)
        #expect(RaioX.avaliar(tipo: .video) == .depois(.video))
        #expect(RaioX.avaliar(tipo: .video).grupo == .depois)
    }

    @Test("Formato de saída")
    func formatoDeSaida() {
        #expect(heic.formatoDeSaida(para: .png) == .png)
        #expect(heic.formatoDeSaida(para: .heic) == .jpeg)
        #expect(AjustesDeImagem.semReceita.formatoDeSaida(para: .heic) == .heic)
    }

    @Test("Ajuste à mão marca só o campo mexido")
    func ajustesAMao() {
        var lote = memorias
        #expect(CampoDosAjustes.diferentes(lote, memorias).isEmpty)
        lote.qualidade = 70
        lote.metadados = .remover
        #expect(CampoDosAjustes.diferentes(lote, memorias) == [.qualidade, .metadados])
    }

    @Test("Qualidade fica entre 50 e 100")
    func qualidade() {
        #expect(AjustesDeImagem(formato: .jpeg, qualidade: 10, ladoMaximo: nil, metadados: .manter).qualidade == 50)
        #expect(AjustesDeImagem(formato: .jpeg, qualidade: 120, ladoMaximo: nil, metadados: .manter).qualidade == 100)
    }
}

@Suite("Nomes de saída")
struct NomesDeSaidaTestes {
    @Test("Troca a extensão quando o formato muda", arguments: [
        ("IMG_4821.HEIC", FormatoDeImagem.jpeg, "IMG_4821.jpg"),
        ("foto.JPEG", .jpeg, "foto.JPEG"),
        ("foto.jpg", .jpeg, "foto.jpg"),
        ("banner.png", .webp, "banner.webp"),
        ("arquivo.final.v2.png", .jpeg, "arquivo.final.v2.jpg"),
        ("semextensao", .jpeg, "semextensao.jpg"),
        ("scan.TIF", .tiff, "scan.TIF"),
    ])
    func nome(original: String, formato: FormatoDeImagem, esperado: String) {
        #expect(NomesDeSaida.nome(original: original, formato: formato) == esperado)
    }

    @Test("Nome livre não diferencia maiúscula")
    func livre() {
        #expect(NomesDeSaida.livre("foto.jpg", existentes: []) == "foto.jpg")
        #expect(NomesDeSaida.livre("foto.jpg", existentes: ["FOTO.JPG"]) == "foto 2.jpg")
        #expect(NomesDeSaida.livre("foto.jpg", existentes: ["foto.jpg", "Foto 2.JPG"]) == "foto 3.jpg")
        #expect(NomesDeSaida.livre("Prontos", existentes: ["Prontos"]) == "Prontos 2")
    }

    @Test("Pasta nova nos dois idiomas")
    func pastaNova() {
        #expect(NomesDeSaida.pastaNova(existentes: ["fotos"], .portugues) == "Prontos")
        #expect(NomesDeSaida.pastaNova(existentes: ["Prontos"], .portugues) == "Prontos 2")
        #expect(NomesDeSaida.pastaNova(existentes: [], .ingles) == "Done")
    }

    @Test("Temporário é escondido")
    func temporario() {
        #expect(NomesDeSaida.temporario(identificador: "abc", extensao: "jpg") == ".prumo-abc.jpg")
        #expect(TipoDeArquivo.ehOcultoDoMac(".prumo-abc.jpg"))
        #expect(TipoDeArquivo.ehOcultoDoMac("._IMG.jpg"))
        #expect(TipoDeArquivo.ehOcultoDoMac(".DS_Store"))
        #expect(!TipoDeArquivo.ehOcultoDoMac("IMG.jpg"))
    }

    @Test("Separar nome e extensão")
    func separar() {
        let a = NomesDeSaida.separar("a.b.jpg")
        #expect(a.base == "a.b" && a.extensao == "jpg")
        let b = NomesDeSaida.separar(".oculto")
        #expect(b.base == ".oculto" && b.extensao.isEmpty)
        let c = NomesDeSaida.separar("sem")
        #expect(c.base == "sem" && c.extensao.isEmpty)
    }

    @Test("Tipo pelo nome")
    func tipo() {
        #expect(TipoDeArquivo.de(extensao: "HEIC") == .imagem)
        #expect(TipoDeArquivo.de(extensao: "mov") == .video)
        #expect(TipoDeArquivo.de(extensao: "zip") == .compactado)
        #expect(TipoDeArquivo.de(extensao: "pdf") == .outro)
    }
}

@Suite("Números e textos")
struct TextosTestes {
    @Test("Tamanho igual ao do Review", arguments: [
        (Int64(486_000_000), Idioma.portugues, "486 MB"),
        (6_200_000_000, .portugues, "6,2 GB"),
        (6_200_000_000, .ingles, "6.2 GB"),
        (820_000, .portugues, "820 KB"),
        (999_600, .ingles, "1.0 MB"),
        (1, .ingles, "1 byte"),
    ])
    func bytes(valor: Int64, idioma: Idioma, esperado: String) {
        #expect(Numeros.bytes(valor, idioma) == esperado)
    }

    @Test("Milhar nos dois idiomas")
    func milhar() {
        #expect(Numeros.inteiro(2400, .portugues) == "2.400")
        #expect(Numeros.inteiro(2400, .ingles) == "2,400")
        #expect(Numeros.inteiro(999, .ingles) == "999")
        #expect(Numeros.inteiro(1_234_567, .portugues) == "1.234.567")
    }

    @Test("Cabeçalho do raio-x")
    func cabecalho() {
        #expect(TextosDoRaioX.cabecalho(fora: 17, total: 24, .portugues).titulo == "17 fora do prumo")
        #expect(TextosDoRaioX.cabecalho(fora: 17, total: 24, .ingles).titulo == "17 out of plumb")
        #expect(TextosDoRaioX.cabecalho(fora: 0, total: 5, .portugues).titulo == "Tudo no prumo")
    }

    @Test("Todo grupo tem título e destino nos dois idiomas")
    func grupos() {
        for grupo in GrupoDoRaioX.allCases {
            for idioma in Idioma.allCases {
                #expect(!TextosDoRaioX.titulo(grupo, CatalogoDeReceitas.memorias.ajustes, idioma).isEmpty)
                #expect(!TextosDoRaioX.destino(grupo, CatalogoDeReceitas.memorias.ajustes, idioma).isEmpty)
            }
        }
        #expect(TextosDoRaioX.titulo(.tamanho, CatalogoDeReceitas.memorias.ajustes, .ingles) == "Larger than 2,400 px")
    }

    @Test("Sugestão de receita")
    func sugestao() {
        #expect(Textos.receitaSugerida(heic: 3, ultima: nil) == CatalogoDeReceitas.heicParaJPEG)
        #expect(Textos.receitaSugerida(heic: 0, ultima: nil) == CatalogoDeReceitas.memorias)
        #expect(Textos.receitaSugerida(heic: 3, ultima: CatalogoDeReceitas.bsurda) == CatalogoDeReceitas.bsurda)
        #expect(Textos.sugestao(fotos: 13, heic: 12, ultima: CatalogoDeReceitas.memorias, .portugues)
                == "13 fotos, 12 em HEIC. No último lote você usou Memórias.")
    }

    @Test("Aviso só quando o original muda")
    func aviso() {
        #expect(Textos.avisoDosOriginais(.pastaNova, .portugues) == nil)
        #expect(Textos.avisoDosOriginais(.lixeira, .ingles) != nil)
        #expect(Textos.avisoDosOriginais(.sobrescrever, .portugues)?.contains("não tem volta") == true)
    }

    @Test("Erros nos dois idiomas dizem o que houve com o original")
    func erros() {
        let erros: [ErroDoPrumo] = [.naoAbriu, .naoGravou, .conferenciaFalhou, .lixeiraFalhou, .cancelado]
        for erro in erros {
            #expect(erro.texto(.portugues).contains("original"))
            #expect(erro.texto(.ingles).contains("original"))
        }
    }

    @Test("Ficha da receita")
    func fichaDaReceita() {
        #expect(CatalogoDeReceitas.memorias.ficha(.portugues) == "JPEG · 2.400 px · 82 · metadados mantidos")
        #expect(CatalogoDeReceitas.heicParaJPEG.ficha(.ingles) == "HEIC only · JPEG · 90 · metadata kept")
    }

    @Test("Ficha técnica em mono")
    func fichaTecnica() {
        let f = FichaDeImagem(formato: .heic, largura: 4032, altura: 3024, bytes: 2_000_000,
                              temGPS: true, profundidade: 10, perfilDeCor: "Display P3")
        #expect(f.texto(.portugues) == "HEIC · 4032 × 3024 · 10 bits · Display P3 · GPS")
        #expect(f.texto(.ingles) == "HEIC · 4032 × 3024 · 10-bit · Display P3 · GPS")
    }
}

@Suite("Idioma")
struct IdiomaTestes {
    @Test("Segue o primeiro idioma conhecido da lista", arguments: [
        (["en"], Idioma.ingles),
        (["pt-BR"], .portugues),
        (["pt-PT", "en"], .portugues),
        (["fr-FR", "de"], .ingles),
        ([], .ingles),
    ])
    func escolher(preferidos: [String], esperado: Idioma) {
        #expect(Idioma.escolher(preferidos) == esperado)
    }
}

@Suite("Ambientes")
struct AmbientesTestes {
    @Test("O trilho só mostra o que funciona, na ordem dos atalhos")
    func trilho() {
        #expect(Ambiente.noTrilho == [.bancada, .comprimir, .converter])
        #expect(Ambiente.allCases.map(\.numero) == [1, 2, 3, 4, 5, 6])
    }

    @Test("Receita padrão de cada recorte")
    func receitaPadrao() {
        #expect(Ambiente.comprimir.receitaPadrao?.id == CatalogoDeReceitas.memorias.id)
        #expect(Ambiente.converter.receitaPadrao?.id == CatalogoDeReceitas.heicParaJPEG.id)
        #expect(Ambiente.bancada.receitaPadrao == nil)
    }

    @Test("HEIC para JPEG aparece no Comprimir e no Converter")
    func sobreposicao() {
        #expect(CatalogoDeReceitas.doAmbiente(.comprimir).contains { $0.id == CatalogoDeReceitas.heicParaJPEG.id })
        #expect(CatalogoDeReceitas.doAmbiente(.converter).contains { $0.id == CatalogoDeReceitas.heicParaJPEG.id })
        #expect(CatalogoDeReceitas.doAmbiente(.bancada).count == CatalogoDeReceitas.todas.count)
    }

    @Test("O Converter avisa o lado maior mexido na Bancada")
    func foraDoRecorte() {
        #expect(Ambiente.converter.foraDoRecorte([.ladoMaximo, .formato]) == [.ladoMaximo])
        #expect(Ambiente.comprimir.foraDoRecorte([.ladoMaximo, .formato]).isEmpty)
        #expect(TextosDosAmbientes.ajustesNaBancada(2, .portugues) == "2 ajustes feitos na Bancada")
    }

    @Test("Sugestão com motivo")
    func sugestao() {
        #expect(Ambiente.sugerido(formatos: [.heic, .heic, .jpeg]).ambiente == .converter)
        #expect(Ambiente.sugerido(formatos: [.jpeg, .png]).ambiente == .comprimir)
        #expect(Ambiente.sugerido(formatos: [.jpeg, nil]).ambiente == .bancada)
    }

    @Test("Linha de cada arquivo e redução")
    func linhaDoComprimir() {
        let ficha = FichaDeImagem(formato: .heic, largura: 4032, altura: 3024, bytes: 2_700_000, temMetadados: true,
                                  temGPS: false, profundidade: 8, perfilDeCor: nil, giradaEmMetadado: false)
        let memorias = CatalogoDeReceitas.memorias.ajustes
        #expect(RotuloDoRecorte.destino(ficha, ajustes: memorias, muda: true, .portugues) == "HEIC · 4032×3024 · vira JPEG 2400 px")
        #expect(RotuloDoRecorte.reducao(antes: 100, depois: 44) == "-56%")
        #expect(RotuloDoRecorte.resumoDosFormatos([.heic, .heic, .png], .portugues) == "2 HEIC e 1 PNG")
        #expect(TextosDosAmbientes.passos(.comprimir, .portugues) == ["Chegada", "Comprimir", "Pronto"])
        #expect(TextosDosAmbientes.vaoMudar(1, seguem: 1, .ingles) == "1 will change · 1 stays as it is")
        #expect(TextosDosAmbientes.vaoMudar(22, seguem: 2, .portugues) == "22 vão mudar · 2 seguem")
    }
}
