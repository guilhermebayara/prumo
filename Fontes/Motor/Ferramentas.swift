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
/// passa por `aoLer`; se a tarefa for cancelada, o processo é encerrado.
enum Processo {
    struct Resultado {
        let status: Int32
        let saida: Data
        let erros: String
        let cancelado: Bool
    }

    static func rodar(_ executavel: URL, _ argumentos: [String], aoLer: (String) -> Void = { _ in }) throws -> Resultado {
        let processo = Process()
        processo.executableURL = executavel
        processo.arguments = argumentos
        processo.standardInput = FileHandle.nullDevice
        let saida = Pipe()
        let erros = Pipe()
        processo.standardOutput = saida
        processo.standardError = erros

        // Os erros correm à parte, para o processo nunca travar com o cano de erro cheio.
        let coletor = Coletor()
        erros.fileHandleForReading.readabilityHandler = { handle in
            let dados = handle.availableData
            if !dados.isEmpty { coletor.juntar(dados) }
        }

        try processo.run()
        var tudo = Data()
        var pendente = Data()
        var cancelado = false
        let leitor = saida.fileHandleForReading
        while true {
            let dados = leitor.availableData
            if dados.isEmpty { break }
            if Task.isCancelled && !cancelado {
                cancelado = true
                processo.terminate()
            }
            tudo.append(dados)
            pendente.append(dados)
            while let fim = pendente.firstIndex(of: 0x0A) {
                let linha = String(decoding: pendente[pendente.startIndex..<fim], as: UTF8.self)
                pendente.removeSubrange(pendente.startIndex...fim)
                aoLer(linha)
            }
        }
        processo.waitUntilExit()
        erros.fileHandleForReading.readabilityHandler = nil
        coletor.juntar(erros.fileHandleForReading.readDataToEndOfFile())
        return Resultado(status: processo.terminationStatus, saida: tudo, erros: coletor.texto,
                         cancelado: cancelado || Task.isCancelled)
    }

    private final class Coletor: @unchecked Sendable {
        private let trava = NSLock()
        private var dados = Data()

        func juntar(_ novos: Data) {
            trava.lock()
            dados.append(novos)
            trava.unlock()
        }

        var texto: String {
            trava.lock()
            defer { trava.unlock() }
            return String(decoding: dados, as: UTF8.self)
        }
    }
}
