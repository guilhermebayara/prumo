# Revisão: releitura do vídeo depois da junção com a colisão atômica

Para colar no Codex (Astra, esforço alto) ou no Antigravity (Carbon, alto). A revisão comenta no PR 24 (branch `tst-video` de guilhermebayara/prumo). Lista fechada: só os itens abaixo. Achado fora dela entra como observação no fim, sem peso de bloqueio.

## Contexto

A primeira revisão do PR 24 (prompt em `docs/revisoes/video.md`, resposta no comentário do PR) deixou seis itens sem conferir. Os itens 2, 4, 6, 7 e 9 foram corrigidos; o item 5 (folga de duração por faixa e áudio no remux) também, embora pudesse esperar. Para os itens 2 e 6, a branch recebeu a colisão atômica do PR 23 (`tst-colisao-atomica`, já revisada à parte) e o passo 4 da imagem saiu de `Gravacao.converter` para `Gravacao.publicar`, que o vídeo usa agora. O `assentar` da primeira rodada deixou de existir.

## Arquivos

- `Fontes/Motor/Gravacao.swift`: `publicar` (o passo 4 comum), `converter`, `converterVideo` e `entregarIntacto(_:video:para:)`.
- `Fontes/Motor/Recuperacao.swift`: `assinatura` e `completar`, que agora leem em blocos.
- `Fontes/Motor/Video.swift`: ficha com a versão do arquivo, codificação e conferência.
- `Fontes/Motor/Ferramentas.swift`: `Processo.rodar`.
- `Fontes/Motor/Executor.swift`: `TarefaDoLote` com ficha de imagem ou de vídeo.
- `Ferramentas/compilar-ffmpeg.sh` e `project.yml`: conferência das ferramentas no script e no app pronto.
- Testes: `Testes/MotorTestes/VideoTestes.swift` (seção "Revisão do PR 24" e os três últimos), `Testes/MotorTestes/ColisaoParalelaTestes.swift`, `Testes/MotorTestes/GravacaoTestes.swift`.

## Lista fechada

1. **`publicar` é o passo 4 do PR 23 sem mudança.** Compare `publicar` com o passo 4 de `Gravacao.converter` em `tst-colisao-atomica` (commit 70a5a7f). A única diferença esperada é a assinatura vir por parâmetro. Confira as três escolhas, o diário da Lixeira e a reserva do nome de saída.
2. **Vídeo entra no passo 4 nas mesmas condições da imagem.** Em `converterVideo`: a reserva do original pela `VersaoDoArquivo` lida vale do começo ao fim; o temporário é o `Temporario` preso ao descritor da pasta; a assinatura passada a `publicar` é dos bytes que a conferência leu. Diga se há caminho em que o vídeo chega a `publicar` com o temporário mudado depois da conferência.
3. **Parcial nunca fica para trás.** Para cada saída de erro de `converterVideo` antes de `publicar` (ffmpeg ausente, erro, processo calado, cancelamento, conferência, cancelamento antes da troca), confira que o temporário some, inclusive com a pasta renomeada no meio (teste `pastaRenomeada`).
4. **Cancelamento.** `Processo.rodar` encerra o processo no cancelamento e no silêncio de 120 s (SIGTERM, depois SIGKILL). `converterVideo` confere `Task.isCancelled` depois da conferência e antes de `publicar`. Diga se ainda existe janela em que um Parar chega antes da troca e o original muda, ou em que `Processo.rodar` trava.
5. **Original editado durante a conversão.** A versão inclui volume, inode, tamanho, mtime e ctime. Diga se uma edição com a data de modificação reposta, ou uma troca do arquivo pelo Finder, durante os minutos de codificação, sempre leva a `.originalMudou` sem tocar no original.
6. **Colisão de nomes com vídeo.** Confira que a saída de vídeo nunca ocupa o nome de outro arquivo: `clipe.mov` com um `clipe.mp4` vizinho na Lixeira e no sobrescrever, e um vídeo convertido ao lado de uma cópia intacta com o mesmo nome na pasta nova (testes `vizinhoComOMesmoNome` e `colisaoNaPastaNova`).
7. **Assinatura e recuperação em blocos.** `Recuperacao.assinatura` e `Recuperacao.completar` leem por `pread` em blocos de 4 MB. Confira que o resultado é o mesmo da versão anterior (que lia tudo na memória) para qualquer tamanho, inclusive zero e múltiplos exatos do bloco, e que `completar` continua só agindo pelo mesmo descritor.
8. **Build sem ferramenta.** Confira que o app não sai do build sem ffmpeg, ffprobe ou a licença LGPL dentro dele, e que o script não aceita um cache incompleto ou com GPL.

## Como responder

Uma tabela com item, "confere" ou "não confere", e o porquê em uma frase. Para cada "não confere", o caminho exato do problema (arquivo, linha, sequência) e, se der, um teste que falha.
