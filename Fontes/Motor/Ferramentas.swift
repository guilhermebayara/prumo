import Foundation

// Onde estão o ffmpeg e o ffprobe. No app, ao lado do executável (Contents/MacOS), copiados pelo
// build a partir de Ferramentas/bin. Nos testes do pacote, direto de Ferramentas/bin do repositório,
// compilados por Ferramentas/compilar-ffmpeg.sh.

public enum Ferramentas {
    public static let ffmpeg: URL? = procurar("ffmpeg")
    public static let ffprobe: URL? = procurar("ffprobe")

    /// O Prumo trata vídeo só com os dois presentes. Sem eles, vídeo fica para depois no raio-x.
    public static var temVideo: Bool { ffmpeg != nil && ffprobe != nil }

    static func procurar(_ nome: String) -> URL? {
        let fm = FileManager.default
        var candidatos: [URL] = []
        if let doApp = Bundle.main.url(forAuxiliaryExecutable: nome) { candidatos.append(doApp) }
        if let pasta = ProcessInfo.processInfo.environment["PRUMO_FERRAMENTAS"] {
            candidatos.append(URL(fileURLWithPath: pasta).appendingPathComponent(nome))
        }
        // Fontes/Motor/Ferramentas.swift → raiz do repositório.
        let raiz = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        candidatos.append(raiz.appendingPathComponent("Ferramentas/bin/\(nome)"))
        return candidatos.first { fm.isExecutableFile(atPath: $0.path) }
    }
}

/// Um processo de linha de comando, rodado até o fim na tarefa atual. Cada linha da saída padrão
/// passa por `aoLer`. A espera não depende do processo escrever nada: a cada fração de segundo
/// confere se a tarefa foi cancelada e se o processo passou do tempo calado. Nos dois casos o
/// processo recebe SIGTERM e, se não sair em alguns segundos, SIGKILL.
enum Processo {
    struct Resultado {
        let status: Int32
        let saida: Data
        let erros: String
        let cancelado: Bool
        /// Ficou calado além de `silencio` e foi encerrado.
        let calado: Bool
    }

    /// Intervalo entre as conferências da espera.
    static let passo: TimeInterval = 0.1
    /// Quanto o processo tem para sair depois do SIGTERM antes do SIGKILL.
    static let prazoDoSinal: TimeInterval = 3

    /// `silencio`: quanto tempo o processo pode ficar sem escrever nada, em nenhuma das duas
    /// saídas, antes de ser encerrado.
    static func rodar(_ executavel: URL, _ argumentos: [String], silencio: TimeInterval = 120,
                      video: (leitura: FileHandle, escrita: FileHandle)? = nil,
                      aoLer: (String) -> Void = { _ in }) throws -> Resultado {
        let processo = Process()
        processo.executableURL = executavel
        processo.arguments = argumentos
        let saida = Pipe()
        let coletor = Coletor()
        let erros: Pipe?
        if let video {
            // Com fd: o ffmpeg escreve o MP4 na saída padrão e o relê pela entrada
            // padrão. O progresso chega pelo mesmo cano dos avisos do ffmpeg.
            processo.standardInput = video.leitura
            processo.standardOutput = video.escrita
            processo.standardError = saida
            erros = nil
            coletor.fimDosErros()
        } else {
            processo.standardInput = FileHandle.nullDevice
            processo.standardOutput = saida
            erros = Pipe()
            processo.standardError = erros
        }
        saida.fileHandleForReading.readabilityHandler = { handle in
            let dados = handle.availableData
            if dados.isEmpty {
                handle.readabilityHandler = nil
                coletor.fimDaSaida()
            } else {
                coletor.juntarSaida(dados)
            }
        }
        erros?.fileHandleForReading.readabilityHandler = { handle in
            let dados = handle.availableData
            if dados.isEmpty {
                handle.readabilityHandler = nil
                coletor.fimDosErros()
            } else {
                coletor.juntarErros(dados)
            }
        }
        let terminou = DispatchSemaphore(value: 0)
        processo.terminationHandler = { _ in terminou.signal() }

        do {
            try processo.run()
        } catch {
            saida.fileHandleForReading.readabilityHandler = nil
            erros?.fileHandleForReading.readabilityHandler = nil
            throw error
        }

        var tudo = Data()
        var pendente = Data()
        var cancelado = false
        var calado = false
        var sinalEm: Date?
        func entregarLinhas() {
            let novos = coletor.tirarSaida()
            guard !novos.isEmpty else { return }
            tudo.append(novos)
            pendente.append(novos)
            while let fim = pendente.firstIndex(of: 0x0A) {
                let linha = String(decoding: pendente[pendente.startIndex..<fim], as: UTF8.self)
                pendente.removeSubrange(pendente.startIndex...fim)
                aoLer(linha)
            }
        }

        while terminou.wait(timeout: .now() + passo) == .timedOut {
            entregarLinhas()
            if sinalEm == nil {
                if Task.isCancelled {
                    cancelado = true
                } else if Date.now.timeIntervalSince(coletor.ultimaNoticia) > silencio {
                    calado = true
                }
                if cancelado || calado {
                    sinalEm = .now
                    processo.terminate()
                }
            } else if let sinalEm, Date.now.timeIntervalSince(sinalEm) > prazoDoSinal {
                kill(processo.processIdentifier, SIGKILL)
            }
        }

        // O processo saiu. As saídas fecham logo depois; um filho que herdou o cano não pode
        // prender a fila, então a espera pelo fim delas tem prazo.
        let limite = Date.now.addingTimeInterval(1)
        while !coletor.fechou && Date.now < limite { Thread.sleep(forTimeInterval: 0.01) }
        saida.fileHandleForReading.readabilityHandler = nil
        erros?.fileHandleForReading.readabilityHandler = nil
        entregarLinhas()
        if !pendente.isEmpty { aoLer(String(decoding: pendente, as: UTF8.self)) }

        return Resultado(status: processo.terminationStatus, saida: tudo, erros: coletor.textoDosErros,
                         cancelado: cancelado || Task.isCancelled, calado: calado)
    }

    private final class Coletor: @unchecked Sendable {
        private let trava = NSLock()
        private var saida = Data()
        private var erros = Data()
        private var fimSaida = false
        private var fimErros = false
        private var noticia = Date.now

        func juntarSaida(_ dados: Data) { trava.withLock { saida.append(dados); noticia = .now } }
        func juntarErros(_ dados: Data) { trava.withLock { erros.append(dados); noticia = .now } }
        func fimDaSaida() { trava.withLock { fimSaida = true } }
        func fimDosErros() { trava.withLock { fimErros = true } }

        func tirarSaida() -> Data {
            trava.withLock {
                defer { saida.removeAll() }
                return saida
            }
        }

        var ultimaNoticia: Date { trava.withLock { noticia } }
        var fechou: Bool { trava.withLock { fimSaida && fimErros } }
        var textoDosErros: String { trava.withLock { String(decoding: erros, as: UTF8.self) } }
    }
}
