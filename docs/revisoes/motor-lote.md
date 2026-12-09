Codex · GPT-6.2 Astra · High · segunda rodada sobre originais, com corrida entre arquivos em paralelo e estado intermediário; precisa achar o que a primeira não achou.

# Revisão: o motor de lote inteiro, depois dos ambientes

Para colar no Codex, no Mac, dentro do clone de guilhermebayara/prumo. A revisão é de outra família: o código foi escrito pelo Claude. Lista fechada: só os itens abaixo. Achado fora dela entra como observação no fim, sem peso de bloqueio.

## Onde entregar

O código já está na branch `homologacao`, sem PR aberto. Então:

1. `git fetch origin && git switch -c tst-revisao-motor origin/homologacao`.
2. Escreva o resultado em `docs/revisoes/motor-lote-resultado.md`. Não mude nenhum arquivo de código nem de teste.
3. Abra PR com squash para `homologacao`, título "Revisão do motor de lote (Codex)". Não faça o merge.
4. Os casos que reproduzem defeito vão dentro do documento, como blocos de código em Swift Testing no estilo de `Testes/MotorTestes/GravacaoTestes.swift`. Se quiser confirmar um caso rodando, rode no Mac com `swift test --scratch-path build/pacote` numa cópia local, sem commitar o teste.

Escreva em português. Sem travessão e sem a construção "não é x, é y".

## Contexto

O Prumo é um app de Mac (SwiftUI, macOS 27) que converte imagens em lote por receitas. O lote grava a saída de um de três jeitos:

- **Pasta nova** (padrão): a saída vai para uma pasta "Prontos" nova ao lado do lote; o original não muda.
- **Lixeira**: a saída fica ao lado do original, e o original vai para a Lixeira.
- **Sobrescrever**: a saída toma o lugar do original. Quando o formato muda, o original vai para a Lixeira em vez de ser apagado.

A regra que o código promete: o original só muda depois que existe uma saída gravada e conferida; qualquer falha antes disso deixa o original como estava e não deixa temporário para trás; um arquivo em andamento nunca para no meio da troca com o original.

## O que já foi revisado (não repita)

A primeira revisão (docs/revisoes/originais.md, PR 8) cobriu cada arquivo sozinho: falhas antes da troca, Lixeira que falha e devolve, `replaceItemAt` só no mesmo nome, conferência da saída, metadados com Remover e Manter, cancelamento da fila, expansão de pastas e a marca da pasta Prontos. As correções estão em `Testes/MotorTestes/GravacaoTestes.swift`, na suíte "Revisão dos originais". Só volte a esses pontos se achar um caminho que os testes de lá não cobrem.

Esta rodada olha o lote como um todo: arquivos rodando juntos, o app inteiro em volta da fila, e o que os ambientes (PR 14) acrescentaram depois da primeira revisão.

## Arquivos

- `Fontes/Motor/Gravacao.swift`: a ordem dos passos, as três escolhas, `moverParaNomeLivre`, `Identidade`.
- `Fontes/Motor/Executor.swift`: a fila em paralelo (`Fila.rodar`, até quatro de cada vez) e o cancelamento.
- `Fontes/Motor/Entrada.swift`: expansão de pastas e a marca da pasta de saída.
- `Fontes/Motor/Imagem.swift`: codificação, metadados e conferência.
- `Fontes/Regras/Saida.swift`: nomes livres, pasta nova, temporário.
- `App/Bancada/ModeloDaBancada.swift`: `Lote.converter`, `paraConverter`, `Bancada.receber` (com `rodar: true` para favoritas e janela pequena) e `tirar`.
- `App/Ambientes/JanelaPequena.swift`, `App/Ambientes/PainelDoRecorte.swift` e `App/Ambientes/CentrosDosAmbientes.swift`: onde os ambientes disparam a fila e trocam a escolha dos originais.

## Lista fechada

1. **Nomes trocados entre arquivos do mesmo lote, com Lixeira ou Sobrescrever.** Lote na mesma pasta com `foto.png` e `foto.jpg`, receita para JPEG, rodando em paralelo. Com Lixeira, `foto.jpg` vai para a Lixeira e a saída dele procura nome livre, enquanto a saída de `foto.png` também procura `foto.jpg`. Diga se a saída de `foto.png` pode ficar com o nome `foto.jpg` e a de `foto.jpg` virar `foto 2.jpg`, e se o mesmo acontece com Sobrescrever com troca de formato. Nenhum dado se perde nesse caso, mas o nome passa a mentir sobre o conteúdo: diga se o resultado depende da ordem em que as tarefas terminam.
2. **Original de um arquivo tomado como destino de outro.** Ainda com arquivos em paralelo, procure um caminho em que `moverParaNomeLivre` ou `replaceItemAt` de uma tarefa escreva sobre um arquivo que outra tarefa está lendo, conferindo ou prestes a mandar para a Lixeira. Inclua nomes que só diferem em maiúscula (`Foto.JPG` e `foto.jpg` não coexistem no APFS sem diferenciação, mas coexistem num volume que diferencia) e extensões equivalentes (`.jpg` e `.jpeg`).
3. **O mesmo arquivo em dois lotes ao mesmo tempo.** A janela pequena e as favoritas põem na fila sem passar pela tela (`receber(..., rodar: true)`), e a Bancada pode ter outro lote com os mesmos arquivos. Diga o que acontece quando duas filas pegam o mesmo original, com qualquer combinação das três escolhas. Confira se `Identidade` segura o segundo, e se algum caso deixa o original na Lixeira sem saída, ou duas saídas para o mesmo original sem aviso.
4. **App fechado no meio do lote.** ⌘Q, queda do app ou Mac desligado com a fila andando. Para cada escolha, diga em que estado o disco pode ficar: temporário `.prumo-*` escondido para trás, original na Lixeira com a saída ainda no temporário, pasta Prontos pela metade. Diga se existe algum ponto entre `paraLixeira` e `moverParaNomeLivre` em que o original está só na Lixeira e a saída só no temporário escondido, e quanto tempo dura essa janela. Diga se o app limpa ou avisa algo disso na próxima abertura (hoje não há código para isso; confirme).
5. **Falha no meio do lote.** Um lote de 200 arquivos em que o 37º falha (formato sem suporte, disco cheio, volume desmontado no meio). Confira que a falha de um arquivo não interrompe nem estraga os outros, que todo arquivo recebe `terminou`, e que a tela de entrega diz quais falharam. Com disco cheio, diga se `Data.write(.withoutOverwriting)` pode deixar um temporário que não é apagado e se a conferência pega saída truncada nesse caso.
6. **Lote de várias pastas.** `Bancada.receber` usa a pasta do primeiro arquivo como `pastaDeOrigem`, e a pasta Prontos nasce lá. Com arquivos de pastas diferentes soltos juntos, diga se dois arquivos de mesmo nome vindos de pastas diferentes podem colidir de um jeito que os testes atuais não pegam, e se a pasta Prontos pode nascer dentro de uma pasta que também está no lote (e ser lida de novo).
7. **Volumes que não são o disco do Mac.** Pendrive em FAT32 ou exFAT, disco de rede SMB e pasta do iCloud Drive com "Otimizar armazenamento". Para cada um, diga como se comportam `trashItem` (volume sem Lixeira), `replaceItemAt` (é atômico fora do APFS?), o atributo estendido da marca e `Identidade` (`fileResourceIdentifierKey` muda?). Arquivo do iCloud que ainda não foi baixado: o Prumo lê o marcador em vez da foto? Aponte qualquer caminho em que o original some sem estar na Lixeira nem substituído pela saída.
8. **Atalhos e apelidos.** Link simbólico e apelido do Finder soltos diretamente ou dentro de uma pasta. Diga se `Entrada.expandir` os segue, e se Lixeira ou Sobrescrever podem agir sobre o arquivo apontado em vez do link (ou o contrário), com o original de verdade fora da pasta do lote.
9. **Escolha dos originais trocada nos ambientes.** `PainelDoRecorte` deixa trocar Pasta nova, Lixeira e Sobrescrever. Confira que a fila usa o valor do momento em que começou, que trocar a escolha com a fila andando não muda nada nos arquivos em andamento, e que a janela pequena e as favoritas sempre rodam com Pasta nova, como diz o comentário de `JanelaPequena`.
10. **Metadados pelos caminhos novos.** Os ambientes trazem receitas próprias e ajustes que vêm da receita do recorte (`Fontes/Regras/Ambiente.swift`, `Fontes/Regras/Receita.swift`). Confira que nenhuma receita que promete remover metadados chega ao `Imagem.codificar` com `.manter`, inclusive quando o lote troca de ambiente com ⌘1 e quando um ajuste foi mudado à mão fora do recorte. Confira também que `copiarIntacto` (arquivo já no prumo) não leva para a pasta Prontos um arquivo com GPS quando a receita é de remover metadados.

## Como responder

Para cada item: confere ou não confere, com o trecho de código e, quando não confere, um caso que reproduz (de preferência como teste em Swift Testing). Diga o tamanho do estrago em uma linha: perde dado, deixa o original fora do lugar, deixa lixo escondido ou só confunde nome. No fim, separe o que deve ser corrigido antes do vídeo entrar (0.3) do que pode esperar.
