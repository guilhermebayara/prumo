# Brief: interface da 1.0

Decisões do Gui de 12/12/2026 sobre a interface do Prumo para a 1.0. É a referência de design para a construção. A entrada em docs/decisoes.md traz o texto dele; aqui ficam por escrito as peças do quadro que a construção precisa, porque o quadro é um canvas e pode não ser legível de dentro de uma sessão de código.

Quadro: https://claude.ai/artifact/5KPQPFFxu4y3Qui6MsvwD7

- Proposta A: https://claude.ai/artifact/5KPQPFFxu4y3Qui6MsvwD7#page-a
- Peças da B: https://claude.ai/artifact/5KPQPFFxu4y3Qui6MsvwD7#page-b
- Movimento: https://claude.ai/artifact/5KPQPFFxu4y3Qui6MsvwD7#page-movimento
- Tabela do que mudar: https://claude.ai/artifact/5KPQPFFxu4y3Qui6MsvwD7#page-mudancas

O quadro não desenha a mistura de A com B. A decisão dentro do grupo e a barra de entrega aparecem só nas telas da B; na construção, entram na forma da A.

## A forma

- Base é a proposta A, Evolução polida: fica a forma de 07/12 (docs/briefs/telas.md e docs/briefs/ambientes.md), com trilho, barra lateral de lugares, centro e painel à direita.
- O painel aparece em todas as etapas, com o conteúdo de cada uma. O centro para de mudar de largura entre etapas e a receita que roda fica à vista na fila.
- As etapas sobem para a linha do topo. A linha de etapas separada sai e devolve uns 34 pt ao lote.
- A barra lateral ganha o progresso de cada lote, o pendrive ao vivo e Recentes.
- A janela pequena continua, agora com o que está rodando e o último resultado arrastável.
- Da proposta B entram três peças:
  - A decisão de cada problema fica dentro do próprio grupo do raio-x. Você decide onde o problema aparece, sem ir ao painel.
  - Uma barra de entrega embaixo do centro junta originais, saída e botão principal. O aviso dos originais fica sempre colado no botão.
  - Alvos grandes no centro durante o arrasto (Gui, 12/12): enquanto arquivos são arrastados sobre a janela, o centro mostra cartões grandes de destino com a Bancada, os ambientes e as receitas favoritas, e soltar num deles abre o lote ali. O trilho continua aceitando o arrasto como hoje. Tela de referência: https://claude.ai/artifact/5KPQPFFxu4y3Qui6MsvwD7#artboard-B2-chegando-escuro

## Tipografia

- SF Pro na interface, SF Mono nos números (algarismos tabulares no contador da fila), Fraunces na marca e nos títulos grandes.
- Substitui o Inter e o JetBrains Mono da identidade Fio de latão de 07/12. O latão, o azul-noite, os sinais de fio e o ícone Usinado não mudam.

## Originais e fim da fila

- Sobrescrever pede confirmação numa folha do sistema, uma vez por lote. A Lixeira não pede, porque dá para recuperar.
- O aviso em telha e o rótulo novo do botão aparecem no mesmo quadro do clique, sem animação, e ficam até a opção mudar.
- Fim da fila com o Prumo em segundo plano: notificação, um salto do Dock e o glifo da barra de menus parado no centro. Com falha, a notificação diz quantos arquivos falharam. Sem som e sem confete.

## As 12 microinterações

Regra geral: o que responde a você é imediato, até 200 ms, e nunca segura um clique, um atalho ou a escolha dos originais. O que o lote faz sozinho pode assentar, até 420 ms, com um único balanço curto. Com movimento reduzido, toda mola vira um esmaecer de 120 ms, o que gira fica parado, e a informação é a mesma nos dois modos.

| # | Momento | Gatilho | Duração e curva | Movimento reduzido |
|---|---|---|---|---|
| 1 | O arrasto chegando | Arquivos entram na janela ou passam sobre o trilho | Borda de latão em 120 ms, `.easeOut`. Trilho abre com os nomes em 180 ms, `.spring(response: 0.24, dampingFraction: 0.9)`, sem passar do ponto | Borda com esmaecer de 120 ms; trilho mostra os nomes sem deslizar |
| 2 | Soltar: o prumo assenta | O lote é solto. Uma vez, no sinal do lote na barra lateral e no glifo da barra de menus | 420 ms com um balanço curto, `.spring(response: 0.42, dampingFraction: 0.62)`. A leitura começa no mesmo instante | Sinal parado, esmaecer de 120 ms |
| 3 | A leitura | O Prumo começa a ler o lote | Fio de progresso no alto, linear, só se a leitura passar de 300 ms. Contagens com `.contentTransition(.numericText())` e algarismos tabulares | O fio enche igual; contagens trocam sem deslizar |
| 4 | O raio-x se formando | Um arquivo lido sai do prumo | O fio inclina 24° e ganha telha em 260 ms, `.spring(response: 0.3, dampingFraction: 0.7)`. Grupos entram com 20 ms entre um e outro, no máximo 160 ms | Fio já inclinado; grupos entram juntos |
| 5 | Abrir e fechar um grupo | Clique na seta, ← e →, ⌥ clique abre todos | 200 ms, `.spring(response: 0.25, dampingFraction: 0.9)`, seta gira junto. Com centenas de linhas, anima só as visíveis | Abre de uma vez; seta troca de posição |
| 6 | Troca de ambiente | Clique no trilho, ⌘1 a ⌘6 ou menu Visualizar | Seleção desliza no trilho em 220 ms, `matchedGeometryEffect` com `.spring(response: 0.28, dampingFraction: 0.86)`. O centro não desliza: só esmaece em 100 ms o que o ambiente esconde | Seleção pula; conteúdo troca com esmaecer de 120 ms |
| 7 | A fila andando | Contínuo enquanto a fila roda | Peso tracejado gira só na linha ativa, uma volta a cada 1,2 s. Número troca deslizando 6 pt em 160 ms, `.snappy`. Arquivo pronto: tracejado vira fio reto em 200 ms. Dock mostra o progresso e o glifo da barra de menus balança devagar | Nada gira; número troca sem deslizar; a barra segue enchendo |
| 8 | O pronto | O último arquivo termina | Fios à vista voltam a prumo em sequência, 15 ms entre eles, no máximo 150 ms. Um fio de latão se desenha sob o título em 320 ms, `.easeOut`. Em segundo plano, o aviso da seção anterior | Título troca e fios aparecem retos, sem desenho |
| 9 | O erro | Um arquivo falha; a fila segue com os outros | Sinal vira x e a linha dá um tranco de 3 pt em 180 ms. Grupo Falhou entra no topo em 200 ms, `.snappy`. Nunca rouba o foco nem toca som com o app na frente | Sem tranco; grupo entra com esmaecer de 120 ms |
| 10 | Originais: parado de propósito | Escolher Lixeira ou Sobrescrever | Nenhuma animação. Aviso em telha e rótulo novo no mesmo quadro do clique. Sobrescrever pede a folha do sistema, uma vez por lote | Igual |
| 11 | Arrastar a saída | Arrastar a pasta pronta, ou um arquivo da lista, para o Finder, o pendrive ou o AirDrop | A peça se ergue com sombra em 120 ms e segue o cursor. Solta fora de um alvo, volta em 180 ms, `.spring(response: 0.3, dampingFraction: 0.85)`. O resto é do sistema | O sistema cuida; a volta sem deslizar |
| 12 | O que é do sistema | Quick Look (Espaço), menu de contexto, folhas, notificações, ⌘Z desfaz o último ajuste, ⌘⌫ tira do lote com desfazer | As do macOS, sem imitação. O Quick Look sai da linha selecionada porque o Prumo informa onde ela está | O sistema respeita a preferência |

## As 20 mudanças da tabela

Copiadas da página Mudanças do quadro. A coluna "Na 1.0" diz o que vale depois da escolha do Gui (A com três peças da B). Três linhas só da B reabriam decisões de 07/12 ou contradizem a A, e ficam de fora pela própria escolha.

| # | O quê | Por quê | Tipo | Proposta | Trabalho | Na 1.0 |
|---|---|---|---|---|---|---|
| 1 | Tela vazia com um alvo só, Abrir, Colar e um caminho para o lote de ontem | Dois cartões que abrem o mesmo seletor confundem quem chega com pressa | Defeito | A e B | Pequeno | Entra |
| 2 | Painel presente em todas as etapas, com o conteúdo de cada uma | O centro muda de largura a cada etapa e a receita some de vista na fila | Defeito | A e B | Médio | Entra, na forma da A |
| 3 | Sugestão de receita dentro do objeto de latão, com o motivo sob o título | A camada flutuante cobre o raio-x que ela explica | Defeito | A e B | Pequeno | Entra |
| 4 | Seleção na lista, Quick Look, menu de contexto, desfazer e arrastar a saída para o Finder | A casca promete comportamento de Mac e o uso é ao lado do Finder | Defeito | A e B | Médio | Entra |
| 5 | Aviso de fim e de erro: notificação, progresso e selo no Dock, glifo na barra de menus | A fila acaba ou falha sem sinal quando você está em outro app | Defeito | A e B | Pequeno | Entra, como na seção "Originais e fim da fila" |
| 6 | Botão principal sempre com o verbo da receita e a contagem | Rodar e Converter aparecem para a mesma ação | Defeito | A e B | Pequeno | Entra |
| 7 | Lote grande: progresso por arquivo e por grupo, contagens, e "mais 11" no lugar da rolagem | Centenas de fotos e vídeos de vários GB ficam sem forma e sem progresso próprio | Defeito | A e B | Médio | Entra |
| 8 | As doze microinterações, com movimento reduzido | Mudança de estado sem transição perde o contexto, sobretudo no fim da fila e no erro | Defeito | A e B | Médio | Entra |
| 9 | Linha de etapas dentro da linha do topo | Devolve 34 pt ao lote e tira uma repetição do título | Escolha | A | Pequeno | Entra |
| 10 | Barra lateral com progresso, pendrive ao vivo e Recentes | A coluna tem largura e pouco conteúdo até Pendrive e Cliente existirem | Escolha | A | Pequeno | Entra |
| 11 | Janela pequena com o que está rodando e o último resultado arrastável | Hoje ela só recebe | Escolha | A | Pequeno | Entra |
| 12 | Lotes em abas nativas no lugar da barra lateral | A janela cabe ao lado do Finder | Escolha | B | Grande | Fica de fora (a barra lateral continua) |
| 13 | A decisão de cada problema no próprio grupo | Você decide onde o problema aparece, sem ir ao painel | Escolha | B | Médio | Entra |
| 14 | Barra de entrega com originais, saída e o botão | O aviso dos originais fica sempre colado no botão | Escolha | B | Médio | Entra |
| 15 | Título da folha diz a etapa e a linha de etapas sai | Na B a forma não muda entre etapas | Escolha | B | Pequeno | Fica de fora (as etapas sobem para o topo, linha 9) |
| 16 | Alvos grandes no centro durante o arrasto | As favoritas no trilho são alvos de 40 pt para quem arrasta com pressa | Escolha | B | Pequeno | Entra (Gui, 12/12), com o trilho ainda aceitando |
| 17 | Mínimo de 720 pt e Na frente no lugar da janela pequena | Uma forma de janela em vez de duas | Escolha | B | Médio | Fica de fora (a janela pequena continua) |
| 18 | Folha de confirmação para sobrescrever, uma vez por lote | Um ⌘↩ apressado passa por cima do aviso em telha | Escolha | A e B | Pequeno | Entra |
| 19 | SF Pro e SF Mono na interface, Fraunces na marca e nos títulos | Nativo, algarismos tabulares e base comum com o Review | Escolha | A e B | Pequeno | Entra |
| 20 | Textos que dizem o efeito no lugar da máquina | "O Novastar não lê HEVC" diz mais que um código de erro | Escolha | A e B | Pequeno | Entra |

## O que preservar (do quadro)

- O raio-x antes de converter: ler tudo e não tocar em nada até você mandar.
- Agrupar por motivo, que escala para lotes de centenas.
- Os sinais com desenho (fio reto, fio inclinado, peso tracejado, x), que funcionam sem cor.
- O trilho que vira alvo no arrasto.
- A receita como objeto de latão, com o latão só onde há decisão.
- Originais em pasta nova por padrão, com telha quando o destino muda.

## Pontos para a construção

- A janela mantém a largura da A (quatro colunas, mínimo de 1160 pt na leitura do quadro). A janela estreita de 720 pt da B não entra.
- A barra de entrega, a decisão no grupo e os alvos grandes não têm tela desenhada na forma da A. Construir pelas telas da B, encaixadas no centro da A, e conferir no Mac com o Gui antes do merge, por ser visual novo.
- Sobrescrever e a folha de confirmação mexem em originais: a mudança pede a revisão de outra família (CLAUDE.md, Fluxo).
- O que é comum com o Review (casca de Mac, adaptador, visual) não muda sem o Gui. A troca de fonte para SF vale para o Prumo; se o Review deve seguir, é decisão do Gui.
