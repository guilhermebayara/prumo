import Foundation
import Regras

// A fila do lote. Os arquivos rodam em paralelo, até `simultaneos` de cada vez, e cada um avisa
// quando começa e quando termina. Cancelar a fila só impede os que ainda não começaram: um
// arquivo em andamento termina a sua troca com o original, para nunca parar no meio dela.

public struct TarefaDoLote: Sendable, Identifiable {
    public enum Acao: Sendable {
        /// Converte com os ajustes do lote.
        case converter(AjustesDeImagem)
        /// Arquivo no prumo: copia para a pasta nova, quando há uma.
        case copiarIntacto
    }

    public let id: UUID
    public let origem: URL
    public let ficha: FichaDeImagem
    public let acao: Acao

    public init(id: UUID, origem: URL, ficha: FichaDeImagem, acao: Acao) {
        self.id = id
        self.origem = origem
        self.ficha = ficha
        self.acao = acao
    }
}

public enum EventoDaFila: Sendable {
    case comecou(UUID)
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
            await withTaskGroup(of: Void.self) { grupo in
                var pendentes = tarefas[...]
                var ativos = 0
                let limite = max(1, simultaneos)
                while true {
                    while ativos < limite, let tarefa = pendentes.popFirst() {
                        ativos += 1
                        grupo.addTask {
                            if Task.isCancelled {
                                continuacao.yield(.terminou(tarefa.id, .failure(.cancelado)))
                                return
                            }
                            continuacao.yield(.comecou(tarefa.id))
                            continuacao.yield(.terminou(tarefa.id, executar(tarefa, originais: originais, pastaNova: pastaNova)))
                        }
                    }
                    if ativos == 0 { break }
                    _ = await grupo.next()
                    ativos -= 1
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

    static func executar(_ tarefa: TarefaDoLote, originais: Originais, pastaNova: URL?) -> Result<Gravado, ErroDoPrumo> {
        switch tarefa.acao {
        case .converter(let ajustes):
            return Result { () throws(ErroDoPrumo) -> Gravado in
                try Gravacao.converter(tarefa.origem, ficha: tarefa.ficha, ajustes: ajustes,
                                       originais: originais, pastaNova: pastaNova)
            }
        case .copiarIntacto:
            guard originais == .pastaNova, let pastaNova else {
                return .success(Gravado(saida: tarefa.origem, bytes: tarefa.ficha.bytes, original: .intacto))
            }
            return Result { () throws(ErroDoPrumo) -> Gravado in
                let copia = try Gravacao.copiarIntacto(tarefa.origem, para: pastaNova)
                return Gravado(saida: copia, bytes: tarefa.ficha.bytes, original: .intacto)
            }
        }
    }
}
