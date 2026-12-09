Codex · GPT-6.2 Sol · Medium · teste de caso dado, sem mudar código do app; sobe de Light porque reproduzir corrida entre tarefas pede algum juízo na montagem do teste.

# Prompt: teste de colisão de nomes em paralelo

Para colar no Codex, no Mac, dentro do clone de guilhermebayara/prumo. Pode rodar ao mesmo tempo que a revisão do motor (docs/revisoes/motor-lote.md): use uma worktree própria (`git worktree add ../prumo-colisao origin/homologacao`).

---

Você vai escrever testes para o Prumo, um app de Mac (SwiftUI, macOS 27) que converte imagens em lote. Leia antes o `CLAUDE.md` da raiz. Escreva em português, nos testes, nos commits e no PR. Sem travessão e sem a construção "não é x, é y".

## O que falta

A revisão dos originais (docs/revisoes/originais.md, item 4) pediu um teste de que dois arquivos do lote nunca se sobrescrevem quando rodam ao mesmo tempo e dão o mesmo nome de saída. Hoje só existe a versão em série, `colisao()` em `Testes/MotorTestes/GravacaoTestes.swift`. A fila roda até quatro arquivos de cada vez (`Fila.rodar` em `Fontes/Motor/Executor.swift`), e quem escolhe o nome livre é `Gravacao.moverParaNomeLivre` em `Fontes/Motor/Gravacao.swift`: ele lista a pasta, escolhe o primeiro nome livre e move com `moveItem`, que falha se o destino já existe; nesse caso tenta de novo.

## Onde trabalhar

- Branch `tst-colisao-paralela` a partir de `origin/homologacao`.
- Só arquivos em `Testes/`. Pode criar `Testes/MotorTestes/ColisaoParalelaTestes.swift` ou acrescentar uma suíte em `GravacaoTestes.swift`. Os auxiliares de lá (`Bancada`, `imagem(...)`, `discoDeTeste`) são `private`; copie o que precisar para o arquivo novo em vez de mudar a visibilidade.
- Não mude nada em `Fontes/` nem em `App/`. Se um teste só der para escrever mudando o código do app, pare e explique no PR o que precisaria mudar.
- Use Swift Testing (`import Testing`, `@Suite`, `@Test`, `#expect`), como o resto dos testes. `@testable import Motor` dá acesso a `Gravacao.converter(..., disco:)`, a `Disco` e a `moverParaNomeLivre`.
- Rode com `swift test --scratch-path build/pacote`. Rode a suíte nova pelo menos 20 vezes seguidas (`swift test --scratch-path build/pacote --filter <nome>` num laço) para pegar corrida que só aparece às vezes.

## Casos

1. **Pela fila, pasta nova.** Oito arquivos na mesma pasta que viram o mesmo nome de saída com a receita para JPEG (`IMG_1.png`, `IMG_1.jpg`, `IMG_1.heic` se o Mac gravar HEIC no teste, `IMG_1.tiff` e variações de maiúscula onde o disco permitir), cada um com uma cor ou medida diferente. Rode `Fila.rodar` com `originais: .pastaNova` e `simultaneos: 8`. Espere: oito saídas, todas com nomes diferentes (`IMG_1.jpg`, `IMG_1 2.jpg` e assim por diante), nenhum temporário `.prumo-*` na pasta Prontos, e cada saída vindo de um original diferente (confira pela cor do centro ou pela medida, não pelo nome).
2. **Pela fila, Lixeira.** O mesmo lote com `originais: .lixeira`. Como `Fila.rodar` usa o disco real, a Lixeira de verdade recebe os originais: registre cada um com `limparDepois` para apagar no fim. Espere: oito saídas com nomes diferentes ao lado, os oito originais na Lixeira com o conteúdo de antes, nenhum temporário.
3. **Corrida forçada no nome livre.** Chame `moverParaNomeLivre` com um `mover` de teste que, na primeira tentativa, cria um arquivo no destino escolhido logo antes de mover (outro arquivo do lote chegou primeiro). Espere: o arquivo que já estava lá continua com o conteúdo dele, e a saída vai para o próximo nome livre.
4. **Muitas chamadas ao mesmo tempo.** Chame `Gravacao.converter` de 16 tarefas simultâneas (`withTaskGroup`) para 16 arquivos que dão o mesmo nome de saída na mesma pasta nova. Espere 16 saídas distintas, nenhuma sobrescrita e nenhum temporário.
5. **Cópia intacta junto com conversão.** Um arquivo que já está no prumo é copiado com `copiarIntacto` (ação `.copiarIntacto` na fila) para a mesma pasta Prontos em que outro arquivo do lote está sendo convertido para o mesmo nome. Espere duas saídas com nomes diferentes e a cópia igual byte a byte ao original.

## Se um caso falhar

Mantenha o teste como está, sem `withKnownIssue`, sem desativar e sem mudar o código do app. Abra o PR assim mesmo, marcado como rascunho, e diga no relatório qual caso falhou, quantas vezes em quantas rodadas, e o que você acha que causa. A correção fica com o Claude.

## PR

- Título: "Teste de colisão de nomes em paralelo".
- PR com squash para `homologacao`. Não faça o merge.
- Comece o corpo com uma tabela "O quê | Onde ver", com endereços completos no GitHub para cada arquivo de teste.
- Diga quantas vezes rodou a suíte nova e quantas passaram, e quantos testes o pacote tem no total depois da mudança.
- Não mexa no `CHANGELOG.md`: ele registra o que muda no app, e este PR só traz testes.
