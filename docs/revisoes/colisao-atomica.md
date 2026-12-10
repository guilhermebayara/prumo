Codex · GPT-6.2 Astra · High · corrida entre tarefas e estado intermediário depois de queda; o erro sobrescreve saídas sem aparecer na tela.

# Revisão: reserva do nome final e publicação com marca

Para colar no Codex, no Mac, dentro do clone de guilhermebayara/prumo. O código foi escrito pelo Claude; a revisão é de outra família. Lista fechada: só os itens abaixo. Achado fora dela entra como observação no fim, sem peso de bloqueio.

## Onde entregar

1. `git fetch origin && git switch tst-colisao-atomica` (PR aberto para `homologacao`).
2. Comente no PR, um comentário por item, com "confere" ou "não confere". Não mude código nem teste na branch.
3. Um caso que reproduz defeito vai no comentário como teste em Swift Testing, no estilo de `Testes/MotorTestes/GravacaoTestes.swift`. Para confirmar rodando, use `swift test --scratch-path build/pacote` numa cópia local, sem commitar.

Escreva em português. Sem travessão e sem a construção "não é x, é y".

## Contexto

A branch junta três coisas: a correção da revisão do motor (PR 20, `Fontes/Motor/Reservas.swift` e a publicação com `renamex_np(RENAME_EXCL)`), a suíte de colisão em paralelo (PR 19, `Testes/MotorTestes/ColisaoParalelaTestes.swift`) e uma mudança nova, que é o foco desta rodada: em volumes que recusam `RENAME_EXCL` (exFAT, FAT, alguns compartilhamentos), a saída deixou de ser copiada byte a byte para o nome final. Agora `Disco.publicarComMarca` cria o nome final com `O_EXCL` contendo uma marca pequena (`prumo-reserva <nome do temporário>`) e depois `rename` troca a marca pelo temporário conferido. `Recuperacao.reconciliar` reconhece a marca e conclui a troca na reabertura.

A promessa: nenhuma saída cobre outra saída nem arquivo alheio; o nome final nunca mostra bytes parciais; o original só muda depois de existir saída conferida.

## Arquivos

- `Fontes/Motor/Gravacao.swift`: `Disco.real.mover`, `publicarComMarca`, `trocarMarca`, `temMarca`, `moverParaNomeLivre`.
- `Fontes/Motor/Reservas.swift`: `Reservas.destino` e `Reservas.usar`.
- `Fontes/Motor/Recuperacao.swift`: `reconciliar(_ r: RegistroDaLixeira)`.
- Testes: `ColisaoParalelaTestes.swift`; em `GravacaoTestes.swift`, `publicacaoComMarca` e `quedaDuranteMarca`.

## Lista fechada

1. **Duas saídas para o mesmo nome.** Com a fila em paralelo e com duas filas ao mesmo tempo (Bancada e janela pequena), procure um caminho em que duas tarefas retornem sucesso com o mesmo `saida`, ou em que uma saída cubra outra. Inclua nomes que só diferem em maiúscula num volume que diferencia caixa e num que não diferencia.
2. **Janela entre a marca e o rename.** Entre `temMarca` e `rename` em `trocarMarca`, outro processo pode trocar o arquivo do nome final. Diga se existe caminho, dentro do próprio app, em que isso aconteça, e se fora do app o estrago é maior do que o de antes (cópia com `O_EXCL`).
3. **Falha no meio da publicação com marca.** Escrita da marca que falha, `fsync` que falha, `rename` que falha ou devolve erro depois de concluir (SMB). Para cada um, diga o que fica no nome final e no temporário, e se a Lixeira devolve o original. Confira que a limpeza só remove a marca desta publicação.
4. **Marca reconhecida por engano.** `temMarca` compara tamanho e conteúdo exatos com o nome do temporário, que leva UUID. Diga se um arquivo do usuário ou uma marca de outra publicação pode ser tomada como desta, inclusive quando a origem do `mover` é a Lixeira (devolução do original, sem UUID no nome).
5. **Reabertura depois de queda.** Para Lixeira e Sobrescrever com troca de formato num volume exFAT: queda antes da marca, com a marca no nome final, e depois do rename. Diga se cada estado termina com a saída publicada ou com a pendência informada, sem perder o original. Com Pasta nova não há diário: diga o que fica para trás.
6. **`rename` sobre a marca fora do APFS.** No exFAT e no FAT32, `rename` substitui o destino existente? Se não substituir, o caminho novo falha de forma segura (original volta da Lixeira, nada perdido)? Rode a suíte com `PRUMO_VOLUME_DE_TESTE` apontando para imagens descartáveis desses volumes.
7. **A suíte de colisão é estável.** Rode `swift test --scratch-path build/pacote --filter ColisaoParalelaTestes` 50 vezes no APFS local e 20 em exFAT. Informe quantas rodadas passaram por inteiro e, se alguma falhar, o caso e a mensagem.

## Como responder

Para cada item: confere ou não confere, com o trecho de código e, quando não confere, um caso que reproduz. Diga o tamanho do estrago em uma linha: perde dado, deixa o original fora do lugar, deixa lixo escondido ou só confunde nome.
