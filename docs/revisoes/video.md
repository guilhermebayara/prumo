# Revisão: vídeo e os originais

Para colar no Codex (Astra, esforço alto) ou no Antigravity (Carbon, alto). A revisão comenta no PR da branch `tst-video` de guilhermebayara/prumo. Lista fechada: só os itens abaixo. Achado fora dela entra como observação no fim, sem peso de bloqueio.

## Contexto

O Prumo é um app de Mac (SwiftUI, macOS 27) que converte imagens e agora vídeos em lote por receitas. O vídeo passa pelo ffmpeg e pelo ffprobe embutidos no app, em versão LGPL (H.264 pelo VideoToolbox do Mac, MPEG-4 Part 2 e AAC pelos codificadores do ffmpeg). As receitas de telão convertem o codec, tiram HDR e 10 bits, fixam a taxa de quadros, aplicam a rotação nos pixels e deixam o áudio em AAC 48 kHz, sempre em MP4. Quando só a extensão está errada, o arquivo só troca de recipiente, sem recodificar.

O vídeo usa as mesmas três escolhas dos originais da imagem: pasta nova (padrão), Lixeira e sobrescrever. A regra é a mesma: o original só muda depois que existe uma saída gravada e conferida; qualquer falha antes disso deixa o original como estava e não deixa temporário para trás. Para reaproveitar essa parte, o passo 4 da imagem (a troca com o original) saiu de `Gravacao.converter` para `Gravacao.assentar`, que os dois caminhos usam agora. Diferente da imagem, um vídeo em andamento pode ser parado no meio da codificação: o ffmpeg é encerrado e a saída parcial descartada.

## Arquivos

- `Fontes/Motor/Gravacao.swift`: `converterVideo`, `assentar` (extraído do caminho da imagem) e `converter`.
- `Fontes/Motor/Video.swift`: ficha pelo ffprobe, codificação e conferência.
- `Fontes/Motor/Ferramentas.swift`: onde o app acha o ffmpeg e `Processo.rodar` (leitura das saídas, cancelamento).
- `Fontes/Motor/Executor.swift`: a fila com um vídeo de cada vez e os eventos de progresso.
- `Fontes/Regras/Video.swift`: ficha do ffprobe, ajustes e `ComandoDeVideo.argumentos`.
- `Fontes/Regras/RaioX.swift` e `Fontes/Regras/Saida.swift`: motivos de vídeo e nome de saída.
- `Ferramentas/compilar-ffmpeg.sh` e `project.yml`: como o ffmpeg é compilado e entra no app.
- Testes: `Testes/MotorTestes/VideoTestes.swift`, `Testes/MotorTestes/GravacaoTestes.swift`, `Testes/RegrasTestes/VideoTestes.swift`.

## Lista fechada

1. **A extração de `assentar` não mudou a imagem.** Compare o passo 4 de antes (branch `homologacao`, `Gravacao.converter`) com `assentar`. Confira que a imagem segue com o mesmo comportamento nas três escolhas, inclusive a releitura da identidade antes de mexer no original e a devolução da Lixeira.
2. **Original intacto em toda falha de vídeo antes da troca.** Para cada saída de erro de `converterVideo` antes de `assentar` (ffmpeg ausente, ffmpeg com erro, cancelamento, conferência), confira que o original não foi tocado e que o temporário `.prumo-*.mp4` foi apagado, também quando o ffmpeg morre depois de começar a escrever.
3. **O ffmpeg nunca escreve por cima.** Confira em `ComandoDeVideo.argumentos` que toda chamada tem `-n` antes da saída e nenhum `-y`, que a saída é sempre o temporário com UUID novo, e que nenhum argumento faz o ffmpeg escrever em outro caminho (passlog, segmento, imagem).
4. **Parar no meio.** Em `Processo.rodar`, o cancelamento encerra o ffmpeg e o erro é `.paradoNoMeio`. Diga se existe janela em que a tarefa é cancelada mas o ffmpeg termina normalmente e a saída segue para `assentar` sem ser conferida, ou em que a conferência é cortada e mesmo assim passa. Diga também se `Processo.rodar` pode travar (cano de erro cheio, processo que não fecha a saída).
5. **Conferência do vídeo.** `Video.conferir` lê a saída no ffprobe (codec, 8 bits, sem HDR, sem rotação, áudio AAC 48 kHz quando o original tinha áudio, duração com folga de 0,5 s ou 2%) e decodifica tudo com `-xerror`. Diga se isso pega saída cortada, sem áudio, com só parte da duração ou com o codec errado, e se a folga deixa passar um vídeo encurtado de verdade.
6. **Sobrescrever no mesmo nome.** Vídeo `clipe.MP4` sai `clipe.MP4` e usa a troca no lugar; `clipe.MOV` sai `clipe.mp4` e manda o original para a Lixeira. Confira que nenhum arquivo diferente do original é sobrescrito, incluindo `clipe.mov` e `clipe.mp4` no mesmo lote, e um `clipe.mp4` da pasta que não está no lote.
7. **Identidade do original.** `converterVideo` confere `Identidade` antes de codificar e `assentar` confere de novo antes da troca. Codificar vídeo leva minutos: diga se uma mudança no original durante esse tempo (outro app gravando, arquivo trocado pelo Finder) é sempre pega.
8. **Fila.** Em `Fila.rodar`, confira que só um vídeo roda de cada vez, que imagens seguem em paralelo com ele, que nenhum evento se perde e que todo arquivo que entrou recebe `terminou`, também com cancelamento.
9. **Licença do ffmpeg.** Confira em `Ferramentas/compilar-ffmpeg.sh` que o binário sai sem GPL nem nonfree, que nada do Homebrew entra por acaso, e que o texto da licença e a origem do código vão dentro do app.

## Como responder

Para cada item: confere ou não confere, com o trecho de código e, quando não confere, um caso que reproduz (de preferência como teste em Swift Testing no estilo de `VideoTestes.swift` do Motor). Separe no fim o que segura o merge do que pode esperar.
