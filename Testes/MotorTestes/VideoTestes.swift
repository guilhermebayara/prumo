// O vídeo pelo ffmpeg embutido, com clipes sintéticos feitos pelo próprio ffmpeg numa pasta
// temporária. Só roda com Ferramentas/bin compilado (Ferramentas/compilar-ffmpeg.sh).
import Foundation
@testable import Motor
import Regras
import Synchronization
import Testing

/// Pasta temporária própria de cada teste, com a Lixeira de mentira dentro dela.
private final class Mesa {
    let pasta: URL
    let lixeira: URL

    init() throws {
        pasta = FileManager.default.temporaryDirectory
            .appendingPathComponent("prumo-video-\(UUID().uuidString)", isDirectory: true)
        lixeira = pasta.appendingPathComponent("Lixeira de teste", isDirectory: true)
        try FileManager.default.createDirectory(at: lixeira, withIntermediateDirectories: true)
    }

    deinit { try? FileManager.default.removeItem(at: pasta) }

    var disco: Disco {
        var disco = Disco.real
        disco.pastaDoDiario = pasta.appendingPathComponent("Diario", isDirectory: true)
        let lixeira = lixeira
        disco.paraLixeira = { url in
            let destino = lixeira.appendingPathComponent(url.lastPathComponent)
            try FileManager.default.moveItem(at: url, to: destino)
            return destino
        }
        return disco
    }

    enum Tipo {
        /// HEVC 10 bits HLG com áudio 44,1 kHz, como o iPhone grava.
        case iphone
        /// H.264 8 bits com AAC 48 kHz: só o recipiente pode estar errado.
        case h264
    }

    /// Faz um clipe sintético com o ffmpeg do Prumo.
    @discardableResult
    func clipe(_ nome: String, _ tipo: Tipo, segundos: Int = 2) throws -> URL {
        let url = pasta.appendingPathComponent(nome)
        let ffmpeg = try #require(Ferramentas.ffmpeg)
        var a = ["-nostdin", "-hide_banner", "-v", "error",
                 "-f", "lavfi", "-i", "testsrc2=size=640x360:rate=30:duration=\(segundos)",
                 "-f", "lavfi", "-i", "sine=frequency=440:sample_rate=\(tipo == .iphone ? 44100 : 48000):duration=\(segundos)"]
        switch tipo {
        case .iphone:
            // A marca de cor vai nos quadros (setparams); só nas opções de saída ela some.
            a += ["-vf", "setparams=range=tv:color_primaries=bt2020:color_trc=arib-std-b67:colorspace=bt2020nc,format=p010le",
                  "-c:v", "hevc_videotoolbox", "-profile:v", "main10", "-b:v", "8M", "-tag:v", "hvc1",
                  "-color_primaries", "bt2020", "-color_trc", "arib-std-b67", "-colorspace", "bt2020nc"]
        case .h264:
            a += ["-c:v", "h264_videotoolbox", "-pix_fmt", "yuv420p"]
        }
        a += ["-c:a", "aac", "-shortest", url.path]
        let r = try Processo.rodar(ffmpeg, a)
        #expect(r.status == 0, "\(r.erros)")
        return url
    }

    /// O mesmo clipe, girado só no metadado (como o iPhone de pé), sem recodificar.
    func girado(_ origem: URL, graus: Int, nome: String) throws -> URL {
        let url = pasta.appendingPathComponent(nome)
        let ffmpeg = try #require(Ferramentas.ffmpeg)
        let r = try Processo.rodar(ffmpeg, ["-nostdin", "-hide_banner", "-v", "error", "-display_rotation:v:0", "\(graus)",
                                            "-i", origem.path, "-c", "copy", url.path])
        #expect(r.status == 0, "\(r.erros)")
        return url
    }

    func nomes(_ url: URL? = nil) -> Set<String> {
        Set((try? FileManager.default.contentsOfDirectory(atPath: (url ?? pasta).path)) ?? [])
    }

    func temporarios(_ url: URL? = nil) -> [String] { nomes(url).filter { $0.hasPrefix(".prumo-") } }
}

/// Um aviso entre a tarefa e o teste.
private final class Sinal: Sendable {
    let valor = Atomic(false)
}

private let telao = CatalogoDeReceitas.telaoH264.video!
private let mpeg4 = CatalogoDeReceitas.telaoMPEG4.video!

@Suite("Vídeo", .serialized, .enabled(if: Ferramentas.temVideo, "sem Ferramentas/bin; rode Ferramentas/compilar-ffmpeg.sh"))
struct VideoTestes {
    @Test("Lê a ficha do clipe do iPhone pelo ffprobe")
    func ficha() throws {
        let m = try Mesa()
        let url = try m.clipe("IMG_0001.MOV", .iphone)
        let ficha = try Video.ficha(de: url)
        #expect(ficha.codec == "hevc")
        #expect(ficha.bits == 10)
        #expect(ficha.hdr)
        #expect(ficha.taxaDeAudio == 44100)
        #expect(abs(ficha.duracao - 2) < 0.2)
        #expect(throws: ErroDoPrumo.naoAbriu) { try Video.ficha(de: m.lixeira) }
    }

    @Test("HDR do iPhone vira H.264 SDR de 8 bits na pasta nova, e o original não muda")
    func hdrParaTelao() throws {
        let m = try Mesa()
        let url = try m.clipe("IMG_0001.MOV", .iphone)
        let antes = try Data(contentsOf: url)
        let ficha = try Video.ficha(de: url)
        let pasta = try Gravacao.criarPastaNova(em: m.pasta, idioma: .portugues)
        var fracoes: [Double] = []
        let gravado = try Gravacao.converterVideo(url, ficha: ficha, ajustes: telao, originais: .pastaNova,
                                                  pastaNova: pasta) { fracoes.append($0) }
        #expect(gravado.saida.lastPathComponent == "IMG_0001.mp4")
        #expect(gravado.original == .intacto)
        #expect(try Data(contentsOf: url) == antes)
        let saida = try Video.ficha(de: gravado.saida)
        #expect(saida.codec == "h264")
        #expect(saida.bits == 8)
        #expect(!saida.hdr)
        #expect(saida.taxaDeAudio == 48000)
        #expect(fracoes.last == 1)
        #expect(m.temporarios(pasta).isEmpty)
    }

    @Test("HDR de pé só no metadado sai de pé de verdade, nos dois codecs", arguments: [CodecDeVideo.h264, .mpeg4])
    func hdrGirado(codec: CodecDeVideo) throws {
        let m = try Mesa()
        let deitado = try m.clipe("base.mov", .iphone)
        let url = try m.girado(deitado, graus: 90, nome: "IMG_0003.MOV")
        let ficha = try Video.ficha(de: url)
        #expect(ficha.rotacao != 0)
        let pasta = try Gravacao.criarPastaNova(em: m.pasta, idioma: .portugues)
        let ajustes = codec == .h264 ? telao : mpeg4
        let gravado = try Gravacao.converterVideo(url, ficha: ficha, ajustes: ajustes, originais: .pastaNova, pastaNova: pasta)
        let saida = try Video.ficha(de: gravado.saida)
        #expect(saida.rotacao == 0)
        #expect(saida.largura == 360 && saida.altura == 640)
        #expect(!saida.hdr && saida.bits == 8)
    }

    @Test("H.264 em MOV só troca o recipiente, com os fluxos copiados")
    func soRecipiente() throws {
        let m = try Mesa()
        let url = try m.clipe("clipe.mov", .h264)
        let ficha = try Video.ficha(de: url)
        #expect(RaioX.avaliar(ficha, telao, extensao: "mov") == .fora([.recipiente("mov")]))
        let pasta = try Gravacao.criarPastaNova(em: m.pasta, idioma: .portugues)
        let gravado = try Gravacao.converterVideo(url, ficha: ficha, ajustes: telao, originais: .pastaNova, pastaNova: pasta)
        let saida = try Video.ficha(de: gravado.saida)
        #expect(saida.codec == "h264")
        #expect(gravado.saida.pathExtension == "mp4")
    }

    @Test("MPEG-4 Part 2 para o player que só aceita ele")
    func paraMPEG4() throws {
        let m = try Mesa()
        let url = try m.clipe("clipe.mp4", .h264)
        let ficha = try Video.ficha(de: url)
        let pasta = try Gravacao.criarPastaNova(em: m.pasta, idioma: .portugues)
        let gravado = try Gravacao.converterVideo(url, ficha: ficha, ajustes: mpeg4, originais: .pastaNova, pastaNova: pasta)
        #expect(try Video.ficha(de: gravado.saida).codec == "mpeg4")
        #expect(gravado.saida.lastPathComponent == "clipe.mp4")
    }

    @Test("Lixeira: a saída fica ao lado e o MOV vai para a Lixeira")
    func lixeira() throws {
        let m = try Mesa()
        let url = try m.clipe("IMG_0002.MOV", .iphone)
        let ficha = try Video.ficha(de: url)
        let gravado = try Gravacao.converterVideo(url, ficha: ficha, ajustes: telao, originais: .lixeira, pastaNova: nil,
                                                  disco: m.disco) { _ in }
        #expect(!FileManager.default.fileExists(atPath: url.path))
        #expect(m.nomes(m.lixeira) == ["IMG_0002.MOV"])
        #expect(gravado.saida.lastPathComponent == "IMG_0002.mp4")
        #expect(m.temporarios().isEmpty)
        #expect(m.nomes(m.disco.pastaDoDiario).isEmpty)
    }

    @Test("Sobrescrever um MP4 troca no lugar, sem deixar temporário")
    func sobrescrever() throws {
        let m = try Mesa()
        let url = try m.clipe("clipe.mp4", .h264)
        let ficha = try Video.ficha(de: url)
        let gravado = try Gravacao.converterVideo(url, ficha: ficha, ajustes: mpeg4, originais: .sobrescrever, pastaNova: nil,
                                                  disco: m.disco) { _ in }
        #expect(gravado.original == .sobrescrito)
        #expect(try Video.ficha(de: url).codec == "mpeg4")
        #expect(m.temporarios().isEmpty)
        #expect(m.nomes(m.lixeira).isEmpty)
    }

    @Test("Parar no meio descarta a saída e não toca no original", arguments: [Originais.pastaNova, .lixeira, .sobrescrever])
    func pararNoMeio(originais: Originais) async throws {
        let m = try Mesa()
        let url = try m.clipe("longo.MOV", .iphone, segundos: 40)
        let antes = try Data(contentsOf: url)
        let ficha = try Video.ficha(de: url)
        let pasta = originais == .pastaNova ? try Gravacao.criarPastaNova(em: m.pasta, idioma: .portugues) : nil
        let disco = m.disco
        let tarefa = Task.detached {
            Result { () throws(ErroDoPrumo) -> Gravado in
                try Gravacao.converterVideo(url, ficha: ficha, ajustes: mpeg4, originais: originais, pastaNova: pasta,
                                            disco: disco) { _ in }
            }
        }
        try await Task.sleep(for: .milliseconds(600))
        tarefa.cancel()
        let resultado = await tarefa.value
        #expect(throws: ErroDoPrumo.paradoNoMeio) { try resultado.get() }
        #expect(try Data(contentsOf: url) == antes)
        #expect(m.temporarios().isEmpty)
        if let pasta { #expect(m.nomes(pasta).filter { !$0.hasPrefix(".") }.isEmpty) }
        #expect(m.nomes(m.lixeira).isEmpty)
    }

    @Test("Conferência recusa vídeo cortado e codec diferente do pedido")
    func conferencia() throws {
        let m = try Mesa()
        let url = try m.clipe("clipe.mp4", .h264, segundos: 3)
        let ficha = try Video.ficha(de: url)
        #expect(Video.conferir(url, original: ficha, ajustes: telao, soRecipiente: true))
        #expect(!Video.conferir(url, original: ficha, ajustes: mpeg4, soRecipiente: false))

        let dados = try Data(contentsOf: url)
        let cortado = m.pasta.appendingPathComponent("cortado.mp4")
        try dados.prefix(dados.count / 2).write(to: cortado)
        #expect(!Video.conferir(cortado, original: ficha, ajustes: telao, soRecipiente: true))
    }

    @Test("Original que mudou depois da leitura não é tocado")
    func originalMudou() throws {
        let m = try Mesa()
        let url = try m.clipe("clipe.mov", .h264)
        let ficha = try Video.ficha(de: url)
        try Data("outro".utf8).write(to: url)
        #expect(throws: ErroDoPrumo.originalMudou) {
            try Gravacao.converterVideo(url, ficha: ficha, ajustes: telao, originais: .lixeira, pastaNova: nil,
                                        disco: m.disco) { _ in }
        }
        #expect(m.temporarios().isEmpty)
    }

    @Test("A fila roda um vídeo de cada vez e avisa o progresso")
    func filaComVideo() async throws {
        let m = try Mesa()
        var tarefas: [TarefaDoLote] = []
        for i in 1...3 {
            let url = try m.clipe("clipe\(i).mov", .iphone)
            let ficha = try Video.ficha(de: url)
            tarefas.append(TarefaDoLote(id: UUID(), origem: url, video: ficha, acao: .converterVideo(telao)))
        }
        let pasta = try Gravacao.criarPastaNova(em: m.pasta, idioma: .portugues)
        var rodando = 0
        var maximo = 0
        var progressos = 0
        var prontos = 0
        for await evento in Fila.rodar(tarefas, originais: .pastaNova, pastaNova: pasta, simultaneos: 4).eventos {
            switch evento {
            case .comecou:
                rodando += 1
                maximo = max(maximo, rodando)
            case .progresso: progressos += 1
            case .terminou(_, let resultado):
                rodando -= 1
                if (try? resultado.get()) != nil { prontos += 1 }
            }
        }
        #expect(maximo == 1)
        #expect(prontos == 3)
        #expect(progressos >= 3)
    }

    // MARK: Revisão do PR 24

    @Test("Saída com a imagem cortada e o áudio inteiro não passa na conferência")
    func imagemTemDeChegarAoFim() throws {
        let m = try Mesa()
        let entrada = try m.clipe("entrada.mov", .h264, segundos: 10)
        let original = try Video.ficha(de: entrada)
        let saida = m.pasta.appendingPathComponent("curto.mp4")
        let ffmpeg = try #require(Ferramentas.ffmpeg)
        let r = try Processo.rodar(ffmpeg, [
            "-v", "error", "-t", "2", "-i", entrada.path, "-i", entrada.path,
            "-map", "0:v:0", "-map", "1:a:0", "-c", "copy", "-n", saida.path,
        ])
        try #require(r.status == 0)
        #expect(!Video.conferir(saida, original: original, ajustes: telao, soRecipiente: false))
        #expect(!Video.conferir(saida, original: original, ajustes: telao, soRecipiente: true))
    }

    @Test("Troca só de recipiente não aceita áudio diferente do original")
    func remuxComOutroAudio() throws {
        let m = try Mesa()
        let entrada = try m.clipe("entrada.mov", .h264, segundos: 3)
        let original = try Video.ficha(de: entrada)
        let saida = m.pasta.appendingPathComponent("outro.mp4")
        let ffmpeg = try #require(Ferramentas.ffmpeg)
        let r = try Processo.rodar(ffmpeg, ["-v", "error", "-i", entrada.path, "-c:v", "copy",
                                            "-c:a", "aac", "-ar", "44100", "-n", saida.path])
        try #require(r.status == 0)
        #expect(!Video.conferir(saida, original: original, ajustes: telao, soRecipiente: true))
    }

    @Test("Parar chega ao processo mesmo quando ele não escreve nada")
    func processoCalado() async throws {
        let inicio = Date.now
        let tarefa = Task.detached { try Processo.rodar(URL(fileURLWithPath: "/bin/sleep"), ["10"]) }
        try await Task.sleep(for: .milliseconds(250))
        tarefa.cancel()
        let r = try await tarefa.value
        #expect(r.cancelado)
        #expect(Date.now.timeIntervalSince(inicio) < 3)
    }

    @Test("Processo calado além do prazo é encerrado")
    func processoPreso() throws {
        let inicio = Date.now
        let r = try Processo.rodar(URL(fileURLWithPath: "/bin/sleep"), ["10"], silencio: 0.5)
        #expect(r.calado)
        #expect(r.status != 0)
        #expect(Date.now.timeIntervalSince(inicio) < 3)
    }

    @Test("Parar depois da conferência e antes da troca não toca no original", arguments: [Originais.lixeira, .sobrescrever])
    func pararAntesDaTroca(originais: Originais) async throws {
        let m = try Mesa()
        let url = try m.clipe("clipe.mp4", .h264)
        let antes = try Data(contentsOf: url)
        let ficha = try Video.ficha(de: url)
        let disco = m.disco
        let resultado = await Task.detached {
            Result { () throws(ErroDoPrumo) -> Gravado in
                try Gravacao.converterVideo(url, ficha: ficha, ajustes: mpeg4, originais: originais, pastaNova: nil,
                                            disco: disco, antesDaTroca: { withUnsafeCurrentTask { $0?.cancel() } }) { _ in }
            }
        }.value
        #expect(throws: ErroDoPrumo.paradoNoMeio) { try resultado.get() }
        #expect(try Data(contentsOf: url) == antes)
        #expect(m.temporarios().isEmpty)
        #expect(m.nomes(m.lixeira).isEmpty)
    }

    @Test("Edição de um byte com a data reposta durante a conversão não se perde", arguments: [Originais.lixeira, .sobrescrever])
    func edicaoComDataReposta(originais: Originais) throws {
        let m = try Mesa()
        let url = try m.clipe("clipe.mp4", .h264)
        let data = Date(timeIntervalSince1970: 1_800_000_000)
        try FileManager.default.setAttributes([.modificationDate: data], ofItemAtPath: url.path)
        let ficha = try Video.ficha(de: url)
        var editou = false
        #expect(throws: ErroDoPrumo.originalMudou) {
            try Gravacao.converterVideo(url, ficha: ficha, ajustes: mpeg4, originais: originais, pastaNova: nil,
                                        disco: m.disco) { fracao in
                guard fracao >= 1, !editou else { return }
                editou = true
                let h = try! FileHandle(forWritingTo: url)
                try! h.seek(toOffset: 40)
                try! h.write(contentsOf: Data([0x5A]))
                try! h.close()
                try! FileManager.default.setAttributes([.modificationDate: data], ofItemAtPath: url.path)
            }
        }
        #expect(editou)
        let depois = try Data(contentsOf: url)
        #expect(depois[40] == 0x5A)
        #expect(m.temporarios().isEmpty)
    }

    @Test("Pasta renomeada durante a conversão não guarda o parcial")
    func pastaRenomeada() async throws {
        let m = try Mesa()
        let url = try m.clipe("longo.MOV", .iphone, segundos: 120)
        let ficha = try Video.ficha(de: url)
        let pasta = try Gravacao.criarPastaNova(em: m.pasta, idioma: .portugues)
        let renomeada = m.pasta.appendingPathComponent("Renomeada", isDirectory: true)
        // A pasta muda de nome no primeiro aviso de progresso, quando o parcial já existe; o Parar
        // vem logo depois, com a conversão ainda no meio.
        let renomeou = Sinal()
        let tarefa = Task.detached {
            Result { () throws(ErroDoPrumo) -> Gravado in
                try Gravacao.converterVideo(url, ficha: ficha, ajustes: mpeg4, originais: .pastaNova,
                                            pastaNova: pasta) { _ in
                    guard !renomeou.valor.load(ordering: .acquiring) else { return }
                    try? FileManager.default.moveItem(at: pasta, to: renomeada)
                    renomeou.valor.store(true, ordering: .releasing)
                }
            }
        }
        while !renomeou.valor.load(ordering: .acquiring) { try await Task.sleep(for: .milliseconds(10)) }
        tarefa.cancel()
        let resultado = await tarefa.value
        #expect(throws: ErroDoPrumo.paradoNoMeio) { try resultado.get() }
        #expect(m.temporarios(renomeada).isEmpty)
        #expect(m.nomes(renomeada).filter { !$0.hasPrefix(".") }.isEmpty)
    }

    @Test("Lixeira não ocupa o nome de um MP4 vizinho que já existe")
    func vizinhoComOMesmoNome() throws {
        let m = try Mesa()
        let url = try m.clipe("clipe.mov", .iphone)
        let vizinho = try m.clipe("clipe.mp4", .h264)
        let antes = try Data(contentsOf: vizinho)
        let ficha = try Video.ficha(de: url)
        let gravado = try Gravacao.converterVideo(url, ficha: ficha, ajustes: telao, originais: .lixeira, pastaNova: nil,
                                                  disco: m.disco) { _ in }
        #expect(gravado.saida.standardizedFileURL != vizinho.standardizedFileURL)
        #expect(try Data(contentsOf: vizinho) == antes)
        #expect(m.nomes(m.lixeira) == ["clipe.mov"])
        #expect(m.temporarios().isEmpty)
    }

    @Test("Vídeo e cópia intacta que pedem o mesmo nome na pasta nova saem com nomes diferentes")
    func colisaoNaPastaNova() async throws {
        let m = try Mesa()
        let pastaA = m.pasta.appendingPathComponent("A", isDirectory: true)
        let pastaB = m.pasta.appendingPathComponent("B", isDirectory: true)
        try FileManager.default.createDirectory(at: pastaA, withIntermediateDirectories: true)
        try FileManager.default.createDirectory(at: pastaB, withIntermediateDirectories: true)
        let mov = try m.clipe("A/clipe.mov", .iphone)
        let mp4 = try m.clipe("B/clipe.mp4", .h264)
        let tarefas = [
            TarefaDoLote(id: UUID(), origem: mov, video: try Video.ficha(de: mov), acao: .converterVideo(telao)),
            TarefaDoLote(id: UUID(), origem: mp4, video: try Video.ficha(de: mp4), acao: .copiarIntacto),
        ]
        let pasta = try Gravacao.criarPastaNova(em: m.pasta, idioma: .portugues)
        var saidas: [URL] = []
        for await evento in Fila.rodar(tarefas, originais: .pastaNova, pastaNova: pasta).eventos {
            if case .terminou(_, let resultado) = evento { saidas.append(try resultado.get().saida) }
        }
        #expect(saidas.count == 2)
        #expect(Set(saidas.map(\.lastPathComponent)).count == 2)
        #expect(m.nomes(pasta).filter { !$0.hasPrefix(".") }.count == 2)
        #expect(m.temporarios(pasta).isEmpty)
    }

    // MARK: Releitura do PR 24

    @Test("Temporário mudado depois da conferência não é publicado", arguments: [Originais.pastaNova, .lixeira, .sobrescrever])
    func temporarioMudado(originais: Originais) throws {
        let m = try Mesa()
        let url = try m.clipe("clipe.mp4", .h264)
        let antes = try Data(contentsOf: url)
        let ficha = try Video.ficha(de: url)
        let pasta = originais == .pastaNova ? try Gravacao.criarPastaNova(em: m.pasta, idioma: .portugues) : nil
        let onde = pasta ?? m.pasta
        #expect(throws: ErroDoPrumo.conferenciaFalhou) {
            try Gravacao.converterVideo(url, ficha: ficha, ajustes: mpeg4, originais: originais, pastaNova: pasta,
                                        disco: m.disco, antesDaTroca: {
                for nome in m.temporarios(onde) {
                    let h = try! FileHandle(forWritingTo: onde.appendingPathComponent(nome))
                    try! h.truncate(atOffset: 0)
                    try! h.close()
                }
            }) { _ in }
        }
        #expect(try Data(contentsOf: url) == antes)
        #expect(m.temporarios(onde).isEmpty)
        #expect(m.nomes(m.lixeira).isEmpty)
        if let pasta { #expect(m.nomes(pasta).isEmpty) }
    }

    @Test("Parar na entrada da troca no lugar não sobrescreve o original")
    func pararNaTroca() async throws {
        let m = try Mesa()
        let url = try m.clipe("clipe.mp4", .h264)
        let antes = try Data(contentsOf: url)
        let ficha = try Video.ficha(de: url)
        var disco = m.disco
        disco.trocar = { original, novo in
            withUnsafeCurrentTask { $0?.cancel() }
            return try Disco.real.trocar(original, novo)
        }
        let resultado = await Task.detached { [disco] in
            Result { () throws(ErroDoPrumo) -> Gravado in
                try Gravacao.converterVideo(url, ficha: ficha, ajustes: mpeg4, originais: .sobrescrever, pastaNova: nil,
                                            disco: disco) { _ in }
            }
        }.value
        #expect(throws: ErroDoPrumo.paradoNoMeio) { try resultado.get() }
        #expect(try Data(contentsOf: url) == antes)
        #expect(m.temporarios().isEmpty)
    }

    @Test("Parar na fila da Lixeira não manda o original para lá")
    func pararNaLixeira() async throws {
        let m = try Mesa()
        let url = try m.clipe("clipe.mov", .h264)
        let antes = try Data(contentsOf: url)
        let ficha = try Video.ficha(de: url)
        var disco = m.disco
        let falsa = m.disco.paraLixeira
        disco.paraLixeira = { url in
            withUnsafeCurrentTask { $0?.cancel() }
            return try Disco.paraLixeiraEmSerie(url, mandar: falsa)
        }
        let resultado = await Task.detached { [disco] in
            Result { () throws(ErroDoPrumo) -> Gravado in
                try Gravacao.converterVideo(url, ficha: ficha, ajustes: telao, originais: .lixeira, pastaNova: nil,
                                            disco: disco) { _ in }
            }
        }.value
        #expect(throws: ErroDoPrumo.paradoNoMeio) { try resultado.get() }
        #expect(try Data(contentsOf: url) == antes)
        #expect(m.nomes(m.lixeira).isEmpty)
        #expect(m.temporarios().isEmpty)
        #expect(m.nomes(m.disco.pastaDoDiario).isEmpty)
    }

    @Test("O parcial criado depois da troca da pasta fica na renomeada e some no descarte")
    func parcialNaPastaQueTomouOLugar() throws {
        let m = try Mesa()
        let pasta = m.pasta.appendingPathComponent("Prontos", isDirectory: true)
        let renomeada = m.pasta.appendingPathComponent("Renomeada", isDirectory: true)
        try FileManager.default.createDirectory(at: pasta, withIntermediateDirectories: true)
        let trabalho = try Temporario(em: pasta, extensao: "mp4") { _ in
            try FileManager.default.moveItem(at: pasta, to: renomeada)
            try FileManager.default.createDirectory(at: pasta, withIntermediateDirectories: false)
        }
        #expect(!trabalho.noLugar)
        let parcial = Data("parcial".utf8)
        try trabalho.arquivo.write(contentsOf: parcial)
        let criado = renomeada.appendingPathComponent(trabalho.url.lastPathComponent)
        #expect(try Data(contentsOf: criado) == parcial)
        trabalho.descartar()
        #expect(m.temporarios(pasta).isEmpty)
        #expect(m.temporarios(renomeada).isEmpty)
    }

    @Test("Pasta trocada antes da saída do ffmpeg preserva o original e o arquivo alheio")
    func videoComPastaTrocadaAntesDaSaida() throws {
        let m = try Mesa()
        let origem = try m.clipe("clipe.mov", .h264)
        let antes = try Data(contentsOf: origem)
        let ficha = try Video.ficha(de: origem)
        let pasta = try Gravacao.criarPastaNova(em: m.pasta, idioma: .portugues)
        let renomeada = m.pasta.appendingPathComponent("Renomeada", isDirectory: true)
        let alheio = Data("vídeo de outra pessoa".utf8)
        var ocupado: URL?
        var terminou = false
        #expect(throws: ErroDoPrumo.conferenciaFalhou) {
            try Gravacao.converterVideo(origem, ficha: ficha, ajustes: mpeg4, originais: .pastaNova,
                                        pastaNova: pasta, disco: m.disco, antesDeCriar: { url in
                try FileManager.default.moveItem(at: pasta, to: renomeada)
                try FileManager.default.createDirectory(at: pasta, withIntermediateDirectories: false)
                try alheio.write(to: url, options: .withoutOverwriting)
                ocupado = url
            }) { fracao in
                if fracao == 1 { terminou = true }
            }
        }
        let url = try #require(ocupado)
        #expect(terminou)
        #expect(try Data(contentsOf: origem) == antes)
        #expect(try Data(contentsOf: url) == alheio)
        #expect(m.nomes(pasta) == [url.lastPathComponent])
        #expect(m.nomes(renomeada).isEmpty)
    }

    @Test("A segunda passagem do ffmpeg põe o índice antes dos dados do MP4")
    func faststartPorDescritor() throws {
        let m = try Mesa()
        let origem = try m.clipe("clipe.mov", .h264)
        let pasta = try Gravacao.criarPastaNova(em: m.pasta, idioma: .portugues)
        let gravado = try Gravacao.converterVideo(origem, ficha: Video.ficha(de: origem), ajustes: telao,
                                                  originais: .pastaNova, pastaNova: pasta)
        let dados = try Data(contentsOf: gravado.saida)
        let indice = try #require(dados.range(of: Data("moov".utf8)))
        let midia = try #require(dados.range(of: Data("mdat".utf8)))
        #expect(indice.upperBound <= midia.lowerBound)
    }

    @Test("Original encurtado durante a conversão dá original mudado", arguments: [Originais.lixeira, .sobrescrever])
    func originalEncurtado(originais: Originais) throws {
        let m = try Mesa()
        let url = try m.clipe("longo.mp4", .h264, segundos: 30)
        let data = Date(timeIntervalSince1970: 1_800_000_000)
        try FileManager.default.setAttributes([.modificationDate: data], ofItemAtPath: url.path)
        let ficha = try Video.ficha(de: url)
        var editou = false
        #expect(throws: ErroDoPrumo.originalMudou) {
            try Gravacao.converterVideo(url, ficha: ficha, ajustes: mpeg4, originais: originais, pastaNova: nil,
                                        disco: m.disco) { fracao in
                guard fracao > 0.05, !editou else { return }
                editou = true
                let h = try! FileHandle(forWritingTo: url)
                try! h.truncate(atOffset: 16)
                try! h.close()
                try! FileManager.default.setAttributes([.modificationDate: data], ofItemAtPath: url.path)
            }
        }
        #expect(editou)
        #expect(try Data(contentsOf: url).count == 16)
        #expect(m.temporarios().isEmpty)
        #expect(m.nomes(m.lixeira).isEmpty)
    }

    // MARK: Segunda releitura do PR 24

    @Test("Temporário zerado dentro da operação de troca não fica publicado", arguments: [Originais.pastaNova, .lixeira, .sobrescrever])
    func temporarioZeradoNaTroca(originais: Originais) throws {
        let m = try Mesa()
        let url = try m.clipe("clipe.mp4", .h264)
        let antes = try Data(contentsOf: url)
        let ficha = try Video.ficha(de: url)
        let pasta = originais == .pastaNova ? try Gravacao.criarPastaNova(em: m.pasta, idioma: .portugues) : nil
        let zerou = Sinal()
        let zerar: @Sendable (URL) -> Void = { arquivo in
            guard arquivo.lastPathComponent.hasPrefix(".prumo-"),
                  !zerou.valor.exchange(true, ordering: .acquiringAndReleasing) else { return }
            try? FileHandle(forWritingTo: arquivo).truncate(atOffset: 0)
        }
        var disco = m.disco
        disco.mover = { de, para in zerar(de); try Disco.real.mover(de, para) }
        disco.trocar = { original, novo in zerar(novo); return try Disco.real.trocar(original, novo) }
        // Na pasta nova o original não mudou e nada é apagado: o erro aponta a saída que não confere.
        do {
            _ = try Gravacao.converterVideo(url, ficha: ficha, ajustes: mpeg4, originais: originais, pastaNova: pasta,
                                            disco: disco) { _ in }
            Issue.record("a conversão devia falhar")
        } catch {
            if originais == .pastaNova, let pasta {
                guard case .saidaNaoConfere(let saida) = error else { Issue.record("erro \(error)"); return }
                #expect(URL(fileURLWithPath: saida).deletingLastPathComponent().standardizedFileURL.path
                        == pasta.standardizedFileURL.path)
                try FileManager.default.removeItem(atPath: saida)
            } else {
                #expect(error == .conferenciaFalhou)
            }
        }
        let zerado = zerou.valor.load(ordering: .acquiring)
        #expect(zerado)
        #expect(try Data(contentsOf: url) == antes)
        #expect(m.nomes(m.lixeira).isEmpty)
        #expect(m.temporarios().isEmpty)
        if let pasta { #expect(m.nomes(pasta).isEmpty) }
        #expect(m.nomes(m.disco.pastaDoDiario).isEmpty)
    }

    @Test("Parar que já chegou vale antes da ficha velha e da pasta que falta")
    func pararQueJaChegou() async throws {
        let m = try Mesa()
        let url = try m.clipe("clipe.mp4", .h264)
        let ficha = try Video.ficha(de: url)
        try Data("outro".utf8).write(to: url)
        let disco = m.disco
        for (originais, pasta) in [(Originais.lixeira, nil as URL?), (.pastaNova, nil)] {
            let resultado = await Task.detached {
                withUnsafeCurrentTask { $0?.cancel() }
                return Result { () throws(ErroDoPrumo) -> Gravado in
                    try Gravacao.converterVideo(url, ficha: ficha, ajustes: mpeg4, originais: originais, pastaNova: pasta,
                                                disco: disco) { _ in }
                }
            }.value
            #expect(throws: ErroDoPrumo.paradoNoMeio) { try resultado.get() }
        }
    }

    @Test("Rename que publica a saída zerada e devolve erro aponta o arquivo")
    func renameQuePublicaEDevolveErro() throws {
        let m = try Mesa()
        let url = try m.clipe("clipe.mp4", .h264)
        let antes = try Data(contentsOf: url)
        let ficha = try Video.ficha(de: url)
        let pasta = try Gravacao.criarPastaNova(em: m.pasta, idioma: .portugues)
        var disco = m.disco
        disco.mover = { de, para in
            try? FileHandle(forWritingTo: de).truncate(atOffset: 0)
            try Disco.real.mover(de, para)
            throw POSIXError(.ETIMEDOUT)
        }
        do {
            _ = try Gravacao.converterVideo(url, ficha: ficha, ajustes: mpeg4, originais: .pastaNova, pastaNova: pasta,
                                            disco: disco) { _ in }
            Issue.record("a conversão devia falhar")
        } catch {
            guard case .saidaNaoConfere(let saida) = error else { Issue.record("erro \(error)"); return }
            #expect(FileManager.default.fileExists(atPath: saida))
        }
        #expect(try Data(contentsOf: url) == antes)
    }
}
