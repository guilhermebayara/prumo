import Foundation
import Regras

// Vídeo pelo ffmpeg e pelo ffprobe embutidos. Quem cuida dos originais continua sendo a Gravacao:
// aqui só se lê a ficha, se codifica num arquivo temporário e se confere esse arquivo.

public enum Video {
    /// Lê a ficha pelo ffprobe.
    public static func ficha(de url: URL) throws(ErroDoPrumo) -> FichaDeVideo {
        guard let ffprobe = Ferramentas.ffprobe else { throw .semFFmpeg }
        guard Entrada.arquivoRegular(url), let versao = VersaoDoArquivo(url) else { throw .naoAbriu }
        let resultado: Processo.Resultado
        do {
            resultado = try Processo.rodar(ffprobe, ["-v", "error", "-print_format", "json",
                                                     "-show_format", "-show_streams", url.path], silencio: 30)
        } catch {
            throw .naoAbriu
        }
        guard resultado.status == 0, var ficha = FichaDeVideo.doFFprobe(resultado.saida, bytes: versao.bytes)
        else { throw .naoAbriu }
        guard VersaoDoArquivo(url) == versao else { throw .originalMudou }
        ficha.versao = versao
        return ficha
    }

    /// Codifica `origem` no arquivo exclusivo da gravação e avisa o progresso de 0 a 1. Se a
    /// tarefa for cancelada, o ffmpeg é encerrado e o erro é `.paradoNoMeio`.
    static func codificar(_ origem: URL, para saida: Temporario, ficha: FichaDeVideo, ajustes: AjustesDeVideo,
                          motivos: [Motivo], progresso: (Double) -> Void) throws(ErroDoPrumo) {
        guard let ffmpeg = Ferramentas.ffmpeg else { throw .semFFmpeg }
        // fd: usa a saída padrão, então o progresso vai para o canal de erros.
        // Sem extensão no destino, o ffmpeg precisa do formato explícito.
        var argumentos = ComandoDeVideo.argumentos(entrada: origem.path, saida: "fd:", ficha: ficha,
                                                   ajustes: ajustes, motivos: motivos)
        guard let progressoDoComando = argumentos.firstIndex(of: "pipe:1") else { throw .naoGravou }
        argumentos[progressoDoComando] = "pipe:2"
        argumentos.insert(contentsOf: ["-f", "mp4"], at: argumentos.count - 1)
        let leitura = try saida.abrirParaLeitura()
        let total = max(ficha.duracao, 0.001)
        let resultado: Processo.Resultado
        do {
            resultado = try Processo.rodar(ffmpeg, argumentos, video: (leitura, saida.arquivo)) { linha in
                // -progress escreve "out_time_us=1234567" a cada meio segundo.
                guard linha.hasPrefix("out_time_us="), let micro = Double(linha.dropFirst("out_time_us=".count))
                else { return }
                progresso(min(max(micro / 1_000_000 / total, 0), 1))
            }
        } catch {
            throw .naoGravou
        }
        if resultado.cancelado { throw .paradoNoMeio }
        guard resultado.status == 0, !resultado.calado else { throw .naoGravou }
        progresso(1)
    }

    /// Confere a saída: abre no ffprobe com o codec e a cor esperados, cada faixa cobre a mesma
    /// duração do original, o áudio sai como o perfil pede (ou igual ao original, quando só troca
    /// o recipiente), e o arquivo decodifica do começo ao fim sem erro.
    static func conferir(_ saida: URL, original: FichaDeVideo, ajustes: AjustesDeVideo, soRecipiente: Bool) -> Bool {
        guard let ffmpeg = Ferramentas.ffmpeg,
              let gravada = try? ficha(de: saida) else { return false }
        if soRecipiente {
            guard gravada.codec == original.codec, gravada.bits == original.bits, gravada.hdr == original.hdr,
                  gravada.audio == original.audio, gravada.taxaDeAudio == original.taxaDeAudio
            else { return false }
        } else {
            guard gravada.codec == ajustes.codec.nomeNoFFprobe, gravada.bits == 8, !gravada.hdr, gravada.rotacao == 0
            else { return false }
            if original.audio != nil {
                guard gravada.audio == "aac", gravada.taxaDeAudio == 48000 else { return false }
            } else {
                guard gravada.audio == nil else { return false }
            }
        }
        guard gravada.cobre(original) else { return false }

        // Decodifica tudo: um arquivo cortado ou com quadro quebrado não passa. O progresso vai
        // para a saída padrão só para o processo nunca ficar calado durante a espera.
        guard let resultado = try? Processo.rodar(ffmpeg, ["-nostdin", "-hide_banner", "-v", "error", "-xerror",
                                                           "-nostats", "-progress", "pipe:1",
                                                           "-i", saida.path, "-f", "null", "-"])
        else { return false }
        return resultado.status == 0 && !resultado.cancelado && !resultado.calado
            && resultado.erros.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }
}
