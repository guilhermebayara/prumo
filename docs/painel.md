# Painel: Oficina

Quem escreve aqui é o coordenador da Oficina. Regras em CLAUDE.md.
Atualizado: 07/12/2026, 14h (respostas do Gui às primeiras perguntas).

## Situação

- Entrou como produto em 07/12 (código OFI no projetos.md do gestao). Antes era exploração fora do fluxo (GUI-333).
- Repo oficial guilhermebayara/torno, construído do zero. O oficinateste, feito no Antigravity em 06/12, fica como referência de leitura. Torno é o nome atual e o maior candidato a nome final.
- Em espera: o Review vem primeiro (Gui, 07/12).

## Decisões que pesam agora

- Imagem, vídeo e compactado em lote por receitas. PDF fica no Review. Os dois são apps separados com base comum (casca de Mac, adaptador de arquivos, visual); juntar só com o Gui (07/12).
- Review primeiro; torno do zero; meta da primeira versão "ter funcionando, sem necessidade latente" (docs/decisoes.md).

## Pendências do Gui

- Avisar quando o Review tiver avançado o bastante para a Oficina voltar.

## A construir

Quando a Oficina voltar:
- Recorte da primeira versão, a partir do que o oficinateste mostrou (receitas em src/data/recipes.ts).
- Casca de Mac, comum com o Review: herdar a escolha feita lá.
- Primeira thread de construção em tst-<assunto>.
