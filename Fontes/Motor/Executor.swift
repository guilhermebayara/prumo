import Foundation
import Regras

// A fila do lote. Os arquivos rodam em paralelo, até `simultaneos` de cada vez, e cada um avisa
// quando começa e quando termina. Cancelar a fila só impede os que ainda não começaram: um
// arquivo em andamento termina a sua troca com o original, para nunca parar no meio dela.

public struct TarefaDoLote: Sendable, Identifiable {
    public enum Acao: Sendable {
        /// Converte com os ajustes do lote.
        case converter(AjustesDeImagem)
        /// Converte um vídeo pelo perfil de tela.
        case converterVideo(AjustesDeVideo)
        /// Arquivo no prumo: copia para a pasta nova, quando há uma.
        case copiarIntacto
    }

    public let id: UUID
    public let origem: URL
    /// A ficha do arquivo lido: uma das duas existe.
    public let ficha: FichaDeImagem?
    public let video: FichaDeVideo?
    public let acao: Acao

    public var bytes: Int64 { ficha?.bytes ?? video?.bytes ?? 0 }

    public init(id: UUID, origem: URL, ficha: FichaDeImagem, acao: Acao) {
        self.id = id
        self.origem = origem
        self.ficha = ficha
        video = nil
        self.acao = acao
    }

    public init(id: UUID, origem: URL, video: FichaDeVideo, acao: Acao) {
        self.id = id
        self.origem = origem
        ficha = nil
        self.video = video
        self.acao = acao
    }

    /// Vídeo roda um de cada vez: o ffmpeg já ocupa o Mac sozinho.
    var pesada: Bool {
        if case .converterVideo = acao { return true }
        return false
    }
}

public enum EventoDaFila: Sendable {
    case comecou(UUID)
    /// Quanto do arquivo já foi, de 0 a 1 (só vídeo avisa).
    case progresso(UUID, Double)
    case terminou(UUID, Result<Gravado, ErroDoPrumo>)
}

/// Uma fila em andamento: os eventos e o jeito de parar. Parar não corta os eventos: os arquivos
/// em andamento ainda avisam quando terminam, e os que não começaram avisam que foram cancelados.
public struct ExecucaoDaFila: Sendable {
    public let eventos: AsyncStream<EventoDaFila>
    let trabalho: Task<Void, Never>

    public func cancelar() { trabalho.cancel() }
}

public enum Fila {
    /// Roda as tarefas e devolve os eventos na ordem em que acontecem.
    public static func rodar(_ tarefas: [TarefaDoLote], originais: Originais, pastaNova: URL?,
                             simultaneos: Int = Fila.simultaneosPadrao) -> ExecucaoDaFila {
        let (eventos, continuacao) = AsyncStream.makeStream(of: EventoDaFila.self)
        let trabalho = Task.detached(priority: .userInitiated) {
            await withTaskGroup(of: Bool.self) { grupo in
                var pendentes = tarefas
                var ativos = 0
                var pesadaAtiva = false
                let limite = max(1, simultaneos)
                while true {
                    // A próxima que cabe: um vídeo só entra quando nenhum outro está rodando.
                    while ativos < limite,
                          let indice = pendentes.firstIndex(where: { !$0.pesada || !pesadaAtiva }) {
                        let tarefa = pendentes.remove(at: indice)
                        ativos += 1
                        if tarefa.pesada { pesadaAtiva = true }
                        grupo.addTask {
                            if Task.isCancelled {
                                continuacao.yield(.terminou(tarefa.id, .failure(.cancelado)))
                                return tarefa.pesada
                            }
                            continuacao.yield(.comecou(tarefa.id))
                            let resultado = executar(tarefa, originais: originais, pastaNova: pastaNova) { fracao in
                                continuacao.yield(.progresso(tarefa.id, fracao))
                            }
                            continuacao.yield(.terminou(tarefa.id, resultado))
                            return tarefa.pesada
                        }
                    }
                    if ativos == 0 { break }
                    if let terminouPesada = await grupo.next() {
                        ativos -= 1
                        if terminouPesada { pesadaAtiva = false }
                    }
                }
            }
            continuacao.finish()
        }
        // Se quem lê os eventos for embora, a fila para do mesmo jeito.
        continuacao.onTermination = { _ in trabalho.cancel() }
        return ExecucaoDaFila(eventos: eventos, trabalho: trabalho)
    }

    /// Quatro de cada vez, ou menos em Mac com poucos núcleos: foto de 48 MP ocupa centenas de MB
    /// decodificada.
    public static var simultaneosPadrao: Int {
        min(4, max(1, ProcessInfo.processInfo.activeProcessorCount / 2))
    }

    static func executar(_ tarefa: TarefaDoLote, originais: Originais, pastaNova: URL?,
                         progresso: (Double) -> Void = { _ in }) -> Result<Gravado, ErroDoPrumo> {
        switch tarefa.acao {
        case .converter(let ajustes):
            guard let ficha = tarefa.ficha else { return .failure(.naoAbriu) }
            return Result { () throws(ErroDoPrumo) -> Gravado in
                try Gravacao.converter(tarefa.origem, ficha: ficha, ajustes: ajustes,
                                       originais: originais, pastaNova: pastaNova)
            }
        case .converterVideo(let ajustes):
            guard let ficha = tarefa.video else { return .failure(.naoAbriu) }
            return Result { () throws(ErroDoPrumo) -> Gravado in
                try Gravacao.converterVideo(tarefa.origem, ficha: ficha, ajustes: ajustes,
                                            originais: originais, pastaNova: pastaNova, progresso: progresso)
            }
        case .copiarIntacto:
            return Result { () throws(ErroDoPrumo) -> Gravado in
                if originais == .pastaNova && pastaNova == nil { throw .naoGravou }
                let destino = originais == .pastaNova ? pastaNova : nil
                if let video = tarefa.video {
                    return try Gravacao.entregarIntacto(tarefa.origem, video: video, para: destino)
                }
                guard let ficha = tarefa.ficha else { throw .naoAbriu }
                return try Gravacao.entregarIntacto(tarefa.origem, ficha: ficha, para: destino)
            }
        }
    }
}
