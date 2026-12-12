Codex · GPT-6.3 Astra · High · corrida e estado intermediário perto dos originais

# Prompt: descarte do temporário quando a pasta foi trocada

Para colar no Codex, no Mac, dentro do clone de guilhermebayara/prumo. O ffmpeg precisa estar em `Ferramentas/bin` para os testes de vídeo rodarem (`Ferramentas/compilar-ffmpeg.sh`).

---

Você vai corrigir um defeito do Prumo, um app de Mac (SwiftUI, macOS 27) que converte imagem e vídeo em lote. Leia antes o `CLAUDE.md` da raiz. Escreva em português, no código, nos testes, nos commits e no PR. Sem travessão e sem a construção "não é x, é y".

## O defeito

`Temporario` (em `Fontes/Motor/Gravacao.swift`) guarda um descritor da pasta de saída e o caminho `.prumo-<UUID>.<extensão>` dentro dela. Quem grava pelo caminho, como o ffmpeg, escreve onde o caminho levar naquele momento. `descartar()` apaga pelo descritor com `unlinkat` e, quando `noLugar` é falso (a pasta mudou de nome e outra ocupou o caminho antigo), apaga também pelo caminho com `unlink(url.path)`.

Esse segundo `unlink` confia só no nome. Se outro processo criou na pasta que tomou o lugar um arquivo com o mesmo nome `.prumo-<UUID>.<extensão>`, o descarte apaga um arquivo que não é desta gravação. O comentário do método diz que "o que existir com ele lá também só pode ser deste trabalho", e é isso que deixou de valer.

Histórico, para ler se precisar: a primeira releitura do vídeo achou o parcial que sobrava na pasta trocada, e a correção acrescentou o `unlink` pelo caminho. A segunda releitura (prompt em `docs/revisoes/video-releitura-2.md`, item 4; resposta em comentário do PR 24) perguntou se esse apagar pelo caminho alcançava arquivo alheio, e o item ficou para depois (`docs/revisoes/video-releitura-3.md`, primeira linha; `docs/painel.md`, linha do PR 24). Os testes de hoje são `parcialNaPastaQueTomouOLugar` em `Testes/MotorTestes/VideoTestes.swift` e `pastaRenomeada` em `VideoTestes.swift` e em `GravacaoTestes.swift`.

`Temporario` é usado pelo vídeo (`converterVideo`), pela imagem e pelas duas cópias intactas (`copiarIntacto` e `entregarIntacto`). A correção vale para todos.

## O que tem de valer depois

1. O descarte nunca apaga um arquivo que esta gravação não criou, em nenhum caminho, mesmo que o nome seja igual.
2. O parcial que esta gravação criou some, inclusive quando o ffmpeg o criou pelo caminho numa pasta que tomou o lugar da original (o caso de `parcialNaPastaQueTomouOLugar`). Se as duas regras não couberem juntas em algum cenário, a regra 1 vence: sobra escondida é melhor que arquivo alheio apagado. Diga no PR qual cenário sobra.
3. O ffmpeg continua sem escrever por cima de arquivo que não seja desta gravação (hoje é o `-n`). Se a correção mudar como o ffmpeg recebe a saída, a conferência do passo 3 e o `+faststart` têm de continuar funcionando.
4. Nada muda na ordem das gravações do diário, na troca com o original, na Lixeira nem em `Recuperacao`.

Escolha você o caminho da correção e explique no PR por que ele cumpre a regra 1 e onde ainda sobra janela, se sobrar. Uma direção possível é a gravação criar o temporário ela mesma, com exclusividade, pelo descritor da pasta, e guardar a identidade dele (volume e inode) para só apagar pelo caminho o que tiver essa identidade. Confira se isso convive com o `-n` e com o `+faststart` antes de seguir por aí.

## Testes

Escreva primeiro o teste que reproduz o defeito e mostre no PR que ele falha na `homologacao` sem a correção. Use Swift Testing (`import Testing`, `@Suite`, `@Test`, `#expect`), como o resto dos testes, e os auxiliares que já existem em cada arquivo (`Mesa`, `Bancada`).

- **O defeito.** Abra um `Temporario`, renomeie a pasta, crie outra no caminho antigo e, nela, um arquivo com o nome de `trabalho.url` e conteúdo conhecido, criado pelo teste e não pela gravação. Chame `descartar()`. Espere o arquivo alheio intacto, com o mesmo conteúdo.
- **O parcial da gravação.** Mantenha `parcialNaPastaQueTomouOLugar` passando, ajustado ao novo jeito de criar o parcial se for preciso, mas sem afrouxar a expectativa de que o parcial desta gravação some.
- **Pela conversão.** Um teste de `converterVideo` em que a pasta é trocada antes de o ffmpeg criar a saída e a conversão falha ou é cancelada. Espere o original intacto, nenhum temporário desta gravação em nenhuma das duas pastas e nenhum arquivo alheio apagado.
- **Sem regressão.** `pastaRenomeada` nos dois arquivos e os testes de colisão e de troca continuam passando.

Rode com `swift test --scratch-path build/pacote`. Rode os testes novos pelo menos 20 vezes seguidas (`--filter <nome>` num laço). No fim, rode o pacote inteiro uma vez e compile o app em Debug (`xcodebuild -project Prumo.xcodeproj -scheme Prumo -configuration Debug -derivedDataPath build build`).

## Onde trabalhar

- Branch `tst-descarte-video` a partir de `origin/homologacao`.
- Mude só `Temporario` e o que ele precisar em `Fontes/Motor/`, mais os testes em `Testes/MotorTestes/`.
- Não mexa em `App/`, na tela nem nos textos da interface.
- Não mexa em nada que trate o original fora do caminho do descarte: troca, Lixeira, diário, `Recuperacao`, `Reservas`.
- Não mexa na base comum com o Review (casca de Mac, adaptador de arquivos, visual).
- Não mude os argumentos do ffmpeg além do necessário para a saída, nem o script `Ferramentas/compilar-ffmpeg.sh`.

## Se não der

Se a correção pedir mudança fora desse escopo, ou se um teste só passar desativando, afrouxando ou marcando com `withKnownIssue`, pare. Não contorne. Abra o PR como rascunho com o teste que reproduz o defeito, diga o que impediu e o que precisaria mudar. A decisão fica com o Claude e com o Gui.

## PR

- Título: "Descarte do temporário só apaga o que a gravação criou".
- PR com squash para `homologacao`. Não faça o merge.
- Comece o corpo com uma tabela "O quê | Onde ver", com endereços completos no GitHub para cada arquivo mudado e cada teste novo.
- Diga quantas vezes rodou os testes novos e quantas passaram, se o teste do defeito falhou antes da correção, e quantos testes o pacote tem no total depois da mudança (eram 137 no PR 24).
- Acrescente uma linha em `CHANGELOG.md`, no formato que já está lá.
