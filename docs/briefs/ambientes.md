# Brief: ambientes do Prumo

Escolhido pelo Gui em 07/12/2026, no projeto de chats. Artefato: https://claude.ai/artifact/JFHpiELwsFhq5Db7rBa1m4 (página Ambientes, linha A). A decisão, nas palavras dele, está em docs/decisoes.md; este brief só organiza os pontos para a construção. Entra depois da primeira fatia.

## A ideia

A Bancada continua sendo o lugar geral. Ao lado dela, ambientes focados numa tarefa, para encurtar o caminho do arrastar até o pronto. Ambiente é um recorte da Bancada com receita padrão: o foco organiza a tela e não limita o uso.

## Navegação

- Trilho fino de ícones à esquerda da barra lateral de lugares. Só no Prumo: o Review segue com a casca atual.
- O trilho troca o espaço inteiro. Barra lateral e painel mostram só o que o ambiente pede.
- Ambientes e atalhos: Bancada (⌘1), Comprimir (⌘2), Converter (⌘3), Pendrive (⌘4), Entrega (⌘5), Compactar (⌘6).
- Receitas favoritas ficam no trilho, abaixo dos ambientes. Um clique abre o ambiente com a receita marcada; soltar arquivos nela já põe na fila.
- Cada ambiente pode abrir em janela pequena (⌥⌘ e o número), sempre na frente.

## O lote

- O lote é o mesmo objeto em qualquer ambiente. ⌘1 leva para a Bancada sem perder nada.
- Ajustes feitos fora do recorte do ambiente aparecem avisados.
- Ambientes podem se sobrepor: HEIC para JPEG está em Comprimir e em Converter.

## Telão

Telão não é ambiente. MPEG-4 para telão é uma receita favorita no Converter. Os perfis de tela da frente 1 (docs/briefs/funcoes.md) continuam valendo como receitas.

## Para quem for construir

- O trilho mexe na janela do Prumo, que nasce do molde do Review. O que é comum com o Review não muda: o trilho fica do lado do Prumo.
- Soltar arquivos numa receita favorita põe na fila direto. Se a receita mexer nos originais (Lixeira ou sobrescrever), o caso continua pedindo revisão de outra família (CLAUDE.md, "Fluxo"), e o aviso precisa aparecer antes de rodar.
- A janela pequena sempre na frente segue o comportamento de Mac e a identidade Fio de latão (docs/briefs/telas.md).
