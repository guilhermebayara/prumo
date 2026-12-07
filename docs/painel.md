# Painel: Oficina

Quem escreve aqui é o coordenador da Oficina. Regras em CLAUDE.md.
Atualizado: 07/12/2026, 17h (escopo das funções).

## Situação

- Entrou como produto em 07/12 (código OFI no projetos.md do gestao). Antes era exploração fora do fluxo (GUI-333).
- Repo oficial guilhermebayara/torno. O oficinateste, feito no Antigravity em 06/12, foi a exploração; o que reaproveitar de lá o coordenador decide pelo melhor resultado final. Torno é o nome atual e o maior candidato a nome final.
- Em espera: o Review vem primeiro (Gui, 07/12).

## Decisões que pesam agora

- Imagem, vídeo e compactado em lote por receitas. PDF fica no Review. Os dois são apps separados com base comum (casca de Mac, adaptador de arquivos, visual); juntar só com o Gui (07/12).
- Escopo em sete frentes, de perfis de tela a entrega ao cliente; nos telões o foco é o codec, com MPEG-4 para os aparelhos que pedem (docs/briefs/funcoes.md, 07/12).
- Review primeiro; do zero ou reaproveitando o conceito, pelo melhor resultado final; meta da primeira versão "ter funcionando, sem necessidade latente" (docs/decisoes.md).

## Pendências do Gui

- Avisar quando o Review tiver avançado o bastante para a Oficina voltar.

## A construir

Quando a Oficina voltar:
- Recorte da primeira versão dentro do brief de funções (proposta: frentes 1 a 4) e, peça por peça, o que vem do zero e o que se reaproveita do oficinateste (receitas em src/data/recipes.ts).
- Casca de Mac, comum com o Review: herdar a escolha feita lá.
- Primeira thread de construção em tst-<assunto>.
