# Revisão: o cuidado com os originais na primeira fatia

Para colar no Codex (Sol, esforço alto) ou no Antigravity (Neon, alto). A revisão comenta no PR da branch `tst-primeira-fatia` de guilhermebayara/prumo. Lista fechada: só os itens abaixo. Achado fora dela entra como observação no fim, sem peso de bloqueio.

## Contexto

O Prumo é um app de Mac (SwiftUI, macOS 27) que converte imagens em lote por receitas. A primeira fatia grava a saída de três jeitos, à escolha do lote:

- **Pasta nova** (padrão): a saída vai para uma pasta "Prontos" nova ao lado do lote; o original não muda.
- **Lixeira**: a saída fica ao lado do original, e o original vai para a Lixeira.
- **Sobrescrever**: a saída toma o lugar do original. Quando o formato muda (HEIC para JPEG, por exemplo), o original vai para a Lixeira em vez de ser apagado.

A regra que o código promete: o original só muda depois que existe uma saída gravada e conferida; qualquer falha antes disso deixa o original como estava e não deixa arquivo temporário para trás. Um arquivo em andamento nunca para no meio da troca com o original, mesmo se a fila for cancelada.

Também entra aqui a remoção de metadados (receita @bsurda e o controle "Localização e câmera: Remover"), que é o outro erro caro que não aparece na tela.

## Arquivos

- `Fontes/Motor/Gravacao.swift`: a ordem dos passos e as três escolhas.
- `Fontes/Motor/Imagem.swift`: leitura da ficha, codificação, metadados, conferência.
- `Fontes/Motor/Executor.swift`: a fila em paralelo e o cancelamento.
- `Fontes/Regras/Saida.swift`: nomes livres, pasta nova, temporário.
- `App/Bancada/ModeloDaBancada.swift`: como o app monta as tarefas (`Lote.converter`, `paraConverter`) e a expansão de pastas (`Bancada.expandir`).
- Testes: `Testes/MotorTestes/GravacaoTestes.swift` e `Testes/RegrasTestes/RegrasTestes.swift`.

## Lista fechada

1. **Original intacto em toda falha anterior à troca.** Para cada saída de erro de `Gravacao.converter` antes do passo 4, confira que o original não foi tocado e que o temporário `.prumo-*` foi apagado. Inclua falha de codificação, de escrita, de conferência e de formato sem suporte.
2. **Lixeira.** Se `trashItem` falha, a saída não pode ficar gravada e o original fica onde estava. Se `trashItem` dá certo e mover o temporário para o nome final falha, o original volta da Lixeira para o caminho de antes. Aponte qualquer caminho em que o original some sem estar na Lixeira nem substituído pela saída.
3. **Sobrescrever no mesmo nome.** `replaceItemAt` é usado só quando o nome final é igual ao do original (sem diferenciar maiúscula). Confira que não existe caminho em que um arquivo diferente do original seja sobrescrito, incluindo dois arquivos do lote que dão o mesmo nome de saída (`IMG_1.png` e `IMG_1.jpg` para JPEG) e arquivos da mesma pasta que não estão no lote.
4. **Nunca sobrescrever outro arquivo.** `moverParaNomeLivre`, `copiarIntacto` e `criarPastaNova` devem falhar ou escolher outro nome em vez de sobrescrever, também com arquivos rodando em paralelo na mesma pasta. Confira que `moveItem` e `copyItem` não sobrescrevem destino existente no macOS.
5. **Conferência.** `Imagem.conferir` abre a saída gravada e compara formato e maior lado. Diga se isso pega saída truncada ou vazia, e se a tolerância de 1 pixel deixa passar algo errado.
6. **Metadados.** Com `metadados == .remover`, a saída não pode levar GPS, EXIF, IPTC nem TIFF com dados da câmera. Confira também se sobra algo por outro caminho (perfil de cor é permitido; XMP, MakerNote, data e local dentro de outro dicionário não). Com `.manter`, a orientação gravada tem que ser 1, já que os pixels foram girados.
7. **Cancelamento.** Em `Fila.rodar`, cancelar só impede tarefas que ainda não começaram. Confira que uma tarefa em andamento não é interrompida entre o passo 4 e o fim, e que nenhum evento se perde (todo arquivo que entrou na fila recebe `terminou`).
8. **Expansão de pastas.** `Bancada.expandir` não pode trazer arquivos ocultos do Mac, temporários `.prumo-*` nem o conteúdo de pacotes. Diga se soltar a pasta pai de um lote já convertido faz o Prumo reconverter a pasta Prontos, e se isso pode sobrescrever algo.

## Como responder

Para cada item: confere ou não confere, com o trecho de código e, quando não confere, um caso que reproduz (de preferência como teste em Swift Testing no estilo de `GravacaoTestes.swift`). Separe no fim o que segura o merge do que pode esperar.
