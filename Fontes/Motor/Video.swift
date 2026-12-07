import Foundation
import Regras

// Vídeo pelo ffmpeg e pelo ffprobe embutidos. Quem cuida dos originais continua sendo a Gravacao:
// aqui só se lê a ficha, se codifica num arquivo temporário e se confere esse arquivo.

public enum Video {
    /// Lê a ficha pelo ffprobe.
    public static func ficha(de url: URL) throws(ErroDoPrumo) -> FichaDeVideo {
        guard let ffprobe = Ferramentas.ffprobe else { throw .semFFmpeg }
        let bytes = Int64((try? url.resourceValues(forKeys: [.fileSizeKey]))?.fileSize ?? 0)
        let resultado: Processo.Resultado
        do {
            resultado = try Processo.rodar(ffprobe, ["-v", "error", "-print_format", "json",
                                                     "-show_format", "-show_streams", url.path])
        } catch {
            throw .naoAbriu
        }
        guard resultado.status == 0, let ficha = FichaDeVideo.doFFprobe(resultado.saida, bytes: bytes)
        else { throw .naoAbriu }
        return ficha
    }

    /// Codifica `origem` em `saida` (que não pode existir) e avisa o progresso de 0 a 1. Se a
    /// tarefa for cancelada, o ffmpeg é encerrado e o erro é `.paradoNoMeio`.
    static func codificar(_ origem: URL, para saida: URL, ficha: FichaDeVideo, ajustes: AjustesDeVideo,
                          motivos: [Motivo], progresso: (Double) -> Void) throws(ErroDoPrumo) {
        guard let ffmpeg = Ferramentas.ffmpeg else { throw .semFFmpeg }
        let argumentos = ComandoDeVideo.argumentos(entrada: origem.path, saida: saida.path, ficha: ficha,
                                                   ajustes: ajustes, motivos: motivos)
        let total = max(ficha.duracao, 0.001)
        let resultado: Processo.Resultado
        do {
            resultado = try Processo.rodar(ffmpeg, argumentos) { linha in
                // -progress escreve "out_time_us=1234567" a cada meio segundo.
                guard linha.hasPrefix("out_time_us="), let micro = Double(linha.dropFirst("out_time_us=".count))
                else { return }
                progresso(min(max(micro / 1_000_000 / total, 0), 1))
            }
        } catch {
            throw .naoGravou
        }
        if resultado.cancelado { throw .paradoNoMeio }
        guard resultado.status == 0 else { throw .naoGravou }
        progresso(1)
    }

    /// Confere a saída: abre no ffprobe com o codec, a cor e a duração esperados, tem áudio se o
    /// original tinha, e decodifica do começo ao fim sem erro.
    static func conferir(_ saida: URL, original: FichaDeVideo, ajustes: AjustesDeVideo, soRecipiente: Bool) -> Bool {
        guard let ffmpeg = Ferramentas.ffmpeg,
              let gravada = try? ficha(de: saida) else { return false }
        let codecEsperado = soRecipiente ? original.codec : ajustes.codec.nomeNoFFprobe
        guard gravada.codec == codecEsperado else { return false }
        if !soRecipiente {
            guard gravada.bits == 8, !gravada.hdr, gravada.rotacao == 0 else { return false }
            if original.audio != nil {
                guard gravada.audio == "aac", gravada.taxaDeAudio == 48000 else { return false }
            }
        }
        guard (gravada.audio != nil) == (original.audio != nil) else { return false }
        let folga = max(0.5, original.duracao * 0.02)
        guard abs(gravada.duracao - original.duracao) <= folga else { return false }

        // Decodifica tudo: um arquivo cortado ou com quadro quebrado não passa.
        guard let resultado = try? Processo.rodar(ffmpeg, ["-nostdin", "-hide_banner", "-v", "error", "-xerror",
                                                           "-i", saida.path, "-f", "null", "-"])
        else { return false }
        return resultado.status == 0 && !resultado.cancelado
            && resultado.erros.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }
}
