# Brief: conceito de telas do Prumo

Escolhido pelo Gui em 07/12/2026, no projeto de chats. Artefato: https://claude.ai/artifact/JFHpiELwsFhq5Db7rBa1m4 (página Telas · Bancada). A decisão, nas palavras dele, está em docs/decisoes.md; este brief só organiza os pontos para a construção.

## Identidade

Identidade escolhida: a proposta A, Fio de latão, a que a página Telas · Bancada aplica. O prumo como instrumento de ofício, com peso de latão no fio; ícone de prumo de latão sobre fundo azul-noite; latão (#D1A24E e #E8C27C) como cor de destaque; Fraunces nos títulos, Inter no texto e JetBrains Mono nos números. A proposta B, Linha de luz, fica de fora. Detalhe na página Identidade do mesmo artefato. Tipografia trocada em 12/12 por SF Pro, SF Mono e Fraunces (docs/briefs/interface-1-0.md).

## A base

A Bancada com toques das Estações: uma janela com a lista no centro e o painel de ajustes completos à direita, por arquivo e por grupo. Pensada para power user.

## Pontos da decisão

- Arquivo avulso é caso de primeira classe: abre direto nos ajustes, com antes e depois.
- Raio-x agrupado por motivo.
- A linha de etapas no topo só indica onde o lote está.
- Barra lateral feita de lugares: Na bancada e Destinos (pendrive ao vivo, Prontos, Cliente). Arrastar o lote para um destino entrega.
- Receitas numa biblioteca em janela própria (⇧⌘R). Histórico também em janela própria (⌘Y).
- Editor de receita é um formulário com Avançado; o comando ffmpeg fica recolhido por padrão.
- Ajuste feito à mão vale só para o lote; o histórico oferece salvá-lo como perfil.

## Para quem for construir

- Arrastar para um destino escreve no pendrive ou em pasta e pode sobrescrever: é caso de erro caro e pede revisão de outra família (CLAUDE.md, "Fluxo").
- A identidade visual segue o que foi decidido para o Prumo: comportamento de Mac, identidade própria derivada do conceito, conversando com o Mac e com o Review.
