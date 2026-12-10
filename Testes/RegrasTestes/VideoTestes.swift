// Vídeo: a ficha do ffprobe, o raio-x pelo perfil de tela e os argumentos do ffmpeg.
import Foundation
import Regras
import Testing

private func video(_ codec: String = "h264", bits: Int = 8, hdr: Bool = false, variaveis: Bool = false,
                   rotacao: Int = 0, audio: String? = "aac", taxa: Int? = 48000) -> FichaDeVideo {
    FichaDeVideo(codec: codec, largura: 1920, altura: 1080, bits: bits, hdr: hdr, quadrosPorSegundo: 29.97,
                 quadrosVariaveis: variaveis, rotacao: rotacao, audio: audio, taxaDeAudio: taxa,
                 duracao: 42, bytes: 80_000_000)
}

@Suite("Vídeo")
struct VideoTestes {
    let h264 = CatalogoDeReceitas.telaoH264.video!
    let mpeg4 = CatalogoDeReceitas.telaoMPEG4.video!

    @Test("Ficha do ffprobe de um vídeo do iPhone: HEVC 10 bits HLG, girado, quadros variáveis")
    func fichaDoIPhone() throws {
        let json = """
        {"streams":[
          {"codec_type":"video","codec_name":"hevc","width":1920,"height":1080,"pix_fmt":"yuv420p10le",
           "color_transfer":"arib-std-b67","r_frame_rate":"60/1","avg_frame_rate":"16200/601",
           "side_data_list":[{"side_data_type":"Display Matrix","rotation":-90}],"disposition":{"attached_pic":0}},
          {"codec_type":"audio","codec_name":"aac","sample_rate":"44100","channels":2}
        ],"format":{"format_name":"mov,mp4,m4a,3gp,3g2,mj2","duration":"12.034"}}
        """
        let ficha = try #require(FichaDeVideo.doFFprobe(Data(json.utf8), bytes: 10))
        #expect(ficha.codec == "hevc")
        #expect(ficha.bits == 10)
        #expect(ficha.hdr)
        #expect(ficha.quadrosVariaveis)
        #expect(ficha.rotacao == 270)
        #expect(ficha.taxaDeAudio == 44100)
        #expect(abs(ficha.duracao - 12.034) < 0.001)
        #expect(ficha.texto(.portugues) == "HEVC · 1920 × 1080 · 10 bits · HDR · 0:12")

        let veredito = RaioX.avaliar(ficha, h264, extensao: "MOV")
        #expect(veredito == .fora([.codecDeVideo(de: "hevc", para: .h264), .hdr, .quadrosVariaveis, .girado(270),
                                   .audio(codec: "aac", taxa: 44100), .recipiente("MOV")]))
        #expect(veredito.grupo == .codec)
    }

    @Test("Capa embutida não conta como vídeo, e sem vídeo não há ficha")
    func capa() {
        let soCapa = """
        {"streams":[{"codec_type":"video","codec_name":"mjpeg","width":600,"height":600,"disposition":{"attached_pic":1}},
                    {"codec_type":"audio","codec_name":"aac","sample_rate":"48000"}],"format":{"duration":"3"}}
        """
        #expect(FichaDeVideo.doFFprobe(Data(soCapa.utf8), bytes: 1) == nil)
        #expect(FichaDeVideo.doFFprobe(Data("lixo".utf8), bytes: 1) == nil)
    }

    @Test("Rotação pela etiqueta antiga e taxa nominal igual à média")
    func rotacaoAntiga() throws {
        let json = """
        {"streams":[{"codec_type":"video","codec_name":"h264","width":1280,"height":720,"pix_fmt":"yuv420p",
          "r_frame_rate":"30000/1001","avg_frame_rate":"30000/1001","tags":{"rotate":"90"}}],"format":{"duration":"5"}}
        """
        let ficha = try #require(FichaDeVideo.doFFprobe(Data(json.utf8), bytes: 1))
        #expect(ficha.rotacao == 90)
        #expect(!ficha.quadrosVariaveis)
        #expect(ficha.audio == nil)
    }

    @Test("H.264 AAC 48 kHz em MP4 está no prumo; o mesmo em MOV só troca o recipiente")
    func noPrumo() {
        #expect(RaioX.avaliar(video(), h264, extensao: "mp4") == .noPrumo)
        #expect(RaioX.avaliar(video(), h264, extensao: "MP4") == .noPrumo)
        let mov = RaioX.avaliar(video(), h264, extensao: "mov")
        #expect(mov == .fora([.recipiente("mov")]))
        #expect(ComandoDeVideo.soRecipiente(mov.motivos))
        #expect(!ComandoDeVideo.soRecipiente(RaioX.avaliar(video(audio: "pcm_s16le", taxa: 48000), h264, extensao: "mov").motivos))
    }

    @Test("Perfil MPEG-4 pega o H.264, e vídeo sem áudio não reclama de áudio")
    func mpeg4Perfil() {
        #expect(RaioX.avaliar(video(audio: nil, taxa: nil), mpeg4, extensao: "mp4") == .fora([.codecDeVideo(de: "h264", para: .mpeg4)]))
        #expect(RaioX.avaliar(video("mpeg4", audio: nil, taxa: nil), mpeg4, extensao: "mp4") == .noPrumo)
    }

    @Test("10 bits sem HDR tem motivo próprio")
    func dezBits() {
        #expect(RaioX.avaliar(video(bits: 10), h264, extensao: "mp4") == .fora([.bits(10)]))
        #expect(RaioX.avaliar(video(bits: 10), h264, extensao: "mp4").grupo == .cor)
    }

    @Test("Só trocar o recipiente copia os fluxos, sem recodificar")
    func argumentosDoRecipiente() {
        let a = ComandoDeVideo.argumentos(entrada: "/a.mov", saida: "/b.mp4", ficha: video(), ajustes: h264,
                                          motivos: [.recipiente("mov")])
        #expect(a.contains("copy"))
        #expect(!a.contains("h264_videotoolbox"))
        #expect(a.last == "/b.mp4")
        #expect(a[a.count - 2] == "-n")
    }

    @Test("HDR passa pelo scale_vt e sai H.264 por hardware, nunca por cima de nada")
    func argumentosDoHDR() {
        let ficha = video("hevc", bits: 10, hdr: true, audio: "aac", taxa: 44100)
        let a = ComandoDeVideo.argumentos(entrada: "/a.mov", saida: "/b.mp4", ficha: ficha, ajustes: h264,
                                          motivos: RaioX.avaliar(ficha, h264, extensao: "mov").motivos)
        let filtros = try? #require(a.firstIndex(of: "-vf").map { a[$0 + 1] })
        #expect(filtros?.contains("scale_vt") == true)
        #expect(a.contains("h264_videotoolbox"))
        // Quadro de hardware no codificador: nada que force conversão em software.
        #expect(!a.contains("-pix_fmt"))
        #expect(!a.contains("-color_trc"))
        #expect(filtros?.contains("hwdownload") == false)
        #expect(a.contains("48000"))
        #expect(a.contains("cfr"))
        #expect(a.contains("30000/1001"))
        #expect(a[a.count - 2] == "-n")
        #expect(!a.contains("-y"))
    }

    @Test("HDR para MPEG-4 desce o quadro e corrige a marca de cor")
    func hdrParaMPEG4() {
        let ficha = video("hevc", bits: 10, hdr: true)
        let a = ComandoDeVideo.argumentos(entrada: "/a.mov", saida: "/b.mp4", ficha: ficha, ajustes: mpeg4,
                                          motivos: RaioX.avaliar(ficha, mpeg4, extensao: "mov").motivos)
        let filtros = a.firstIndex(of: "-vf").map { a[$0 + 1] } ?? ""
        #expect(filtros.contains("scale_vt"))
        #expect(filtros.contains("hwdownload"))
        #expect(filtros.contains("setparams=range=tv:color_primaries=bt709"))
        #expect(filtros.hasSuffix("format=yuv420p"))
    }

    @Test("MPEG-4 usa o codificador do ffmpeg, e áudio já certo é copiado")
    func argumentosDoMPEG4() {
        let a = ComandoDeVideo.argumentos(entrada: "/a.mp4", saida: "/b.mp4", ficha: video(), ajustes: mpeg4,
                                          motivos: [.codecDeVideo(de: "h264", para: .mpeg4)])
        #expect(a.contains("mpeg4"))
        #expect(!a.contains("scale_vt=color_matrix=bt709:color_primaries=bt709:color_transfer=bt709"))
        let i = a.firstIndex(of: "-c:a")
        #expect(i.map { a[$0 + 1] } == "copy")
        #expect(ComandoDeVideo.qDoMPEG4(90) == 2)
        #expect(ComandoDeVideo.qDoMPEG4(100) == 1)
        #expect(ComandoDeVideo.qDoMPEG4(50) == 6)
    }

    @Test("Taxa constante mais próxima da média")
    func quadros() {
        #expect(ComandoDeVideo.quadrosConstantes(26.95) == "25")
        #expect(ComandoDeVideo.quadrosConstantes(29.6) == "30000/1001")
        #expect(ComandoDeVideo.quadrosConstantes(58) == "60000/1001")
        #expect(ComandoDeVideo.quadrosConstantes(0) == "30")
    }

    @Test("Nome de saída do vídeo")
    func nomes() {
        #expect(NomesDeSaida.nome(original: "clipe.MOV", extensao: "mp4") == "clipe.mp4")
        #expect(NomesDeSaida.nome(original: "clipe.MP4", extensao: "mp4") == "clipe.MP4")
        #expect(NomesDeSaida.nome(original: "sem extensao", extensao: "mp4") == "sem extensao.mp4")
    }

    @Test("Duração como o Finder")
    func duracao() {
        #expect(Numeros.duracao(42.4) == "0:42")
        #expect(Numeros.duracao(725) == "12:05")
        #expect(Numeros.duracao(3729) == "1:02:09")
    }

    @Test("Lote só de vídeo sugere o telão; receita de vídeo é do Converter")
    func sugestao() {
        #expect(Textos.receitaSugerida(heic: 0, fotos: 0, videos: 3, ultima: CatalogoDeReceitas.memorias) == CatalogoDeReceitas.telaoH264)
        #expect(Textos.receitaSugerida(heic: 0, fotos: 0, videos: 3, ultima: CatalogoDeReceitas.telaoMPEG4) == CatalogoDeReceitas.telaoMPEG4)
        #expect(Textos.receitaSugerida(heic: 2, fotos: 5, videos: 1, ultima: CatalogoDeReceitas.telaoMPEG4) == CatalogoDeReceitas.heicParaJPEG)
        #expect(Textos.sugestao(fotos: 0, heic: 0, videos: 2, ultima: nil, .portugues) == "2 vídeos.")
        #expect(Textos.sugestao(fotos: 3, heic: 1, videos: 1, ultima: nil, .ingles) == "3 photos, 1 in HEIC and 1 video.")
        #expect(CatalogoDeReceitas.doAmbiente(.converter).contains(CatalogoDeReceitas.telaoH264))
        #expect(!CatalogoDeReceitas.doAmbiente(.comprimir).contains(CatalogoDeReceitas.telaoH264))
        #expect(Ambiente.converter.receitaPadraoDeVideo == CatalogoDeReceitas.telaoH264)
    }

    @Test("Grupos de vídeo convertem; de outro tipo não")
    func grupos() {
        for grupo in [GrupoDoRaioX.codec, .cor, .quadros, .rotacao, .audio, .recipiente] { #expect(grupo.converte) }
        #expect(!GrupoDoRaioX.outroTipo.converte)
        #expect(Veredito.outroTipo(.video).grupo == .outroTipo)
    }

    @Test("Cada faixa tem que cobrir a duração do original")
    func cobertura() {
        let original = FichaDeVideo(codec: "h264", largura: 1920, altura: 1080, quadrosPorSegundo: 30,
                                    duracao: 10, duracaoDoVideo: 10, duracaoDoAudio: 10, bytes: 1)
        func saida(_ video: Double, _ audio: Double?) -> FichaDeVideo {
            FichaDeVideo(codec: "h264", largura: 1920, altura: 1080, audio: audio == nil ? nil : "aac",
                         duracao: max(video, audio ?? 0), duracaoDoVideo: video, duracaoDoAudio: audio, bytes: 1)
        }
        #expect(saida(10, 10).cobre(original))
        #expect(saida(10.05, 9.98).cobre(original))
        #expect(!saida(2, 10).cobre(original))
        #expect(!saida(10, 2).cobre(original))
        #expect(!saida(9.6, 9.6).cobre(original))
        #expect(!saida(10, nil).cobre(original))
    }

    @Test("Duração da faixa pelo campo ou pela etiqueta do Matroska")
    func duracaoDaFaixa() throws {
        let json = """
        {"streams":[{"codec_type":"video","codec_name":"h264","width":640,"height":360,"r_frame_rate":"30/1",
          "avg_frame_rate":"30/1","tags":{"DURATION":"00:01:02.500000000"}},
          {"codec_type":"audio","codec_name":"aac","sample_rate":"48000","duration":"62.48"}],"format":{"duration":"62.5"}}
        """
        let ficha = try #require(FichaDeVideo.doFFprobe(Data(json.utf8), bytes: 1))
        #expect(ficha.duracaoDoVideo == 62.5)
        #expect(ficha.duracaoDoAudio == 62.48)
    }
}
