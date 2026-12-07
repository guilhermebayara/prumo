# Painel: Prumo

Quem escreve aqui é o coordenador do Prumo. Regras em CLAUDE.md.
Atualizado: 07/12/2026, 19h50 (ícone decidido).

## Situação

- Entrou como produto em 07/12 (código OFI no projetos.md do gestao). Antes era exploração fora do fluxo (GUI-333).
- Repo oficial guilhermebayara/prumo (renomeado de torno). O oficinateste, feito no Antigravity em 06/12, foi a exploração; o que reaproveitar de lá o coordenador decide pelo melhor resultado final.
- Nome fechado: Prumo (Gui, 07/12). Identidade escolhida: Fio de latão. Ícone escolhido: Usinado, montado no Icon Composer (docs/decisoes.md). Conceito de telas escolhido: a Bancada com toques das Estações (docs/briefs/telas.md; artefato https://claude.ai/artifact/JFHpiELwsFhq5Db7rBa1m4, página Telas · Bancada).
- Ambientes decididos (07/12): trilho de ícones à esquerda com Bancada e cinco ambientes focados, mais receitas favoritas (docs/briefs/ambientes.md; mesmo artefato, página Ambientes, linha A).
- Construção liberada pelo Gui em 07/12, depois do merge dos PRs 5 e 6, sem esperar o Review.

## Decisões que pesam agora

- Imagem, vídeo e compactado em lote por receitas. PDF fica no Review. Os dois são apps separados com base comum (casca de Mac, adaptador de arquivos, visual); juntar só com o Gui (07/12).
- Escopo em sete frentes, de perfis de tela a entrega ao cliente; nos telões o foco é o codec, com MPEG-4 para os aparelhos que pedem (docs/briefs/funcoes.md, 07/12).
- Ambientes: cada um é um recorte da Bancada com receita padrão, sobre o mesmo lote; o trilho é só do Prumo e o Review segue com a casca atual (docs/briefs/ambientes.md, 07/12).
- Telas: janela única com lista no centro e ajustes à direita, para power user; barra lateral de lugares, com Destinos que entregam o lote ao arrastar; receitas e histórico em janelas próprias (docs/briefs/telas.md, 07/12).
- Casca de Mac comum com o Review, decidida lá: SwiftUI nativo, macOS 27 no mínimo, casca desenhada pelo app, bilíngue (docs/decisoes.md).
- Do zero ou reaproveitando o conceito, pelo melhor resultado final; meta da primeira versão "ter funcionando, sem necessidade latente" (docs/decisoes.md).

## Pendências do Gui

- Colar a revisão dos originais (docs/revisoes/originais.md, na branch do PR 8) no Codex, com Sol alto.
- Validar o glifo da barra de menus (prumo.usinado.svg) no app SF Symbols.
- Ver o ícone no modo transparente sobre um papel de parede real.

## A construir

- Primeira fatia (PR 8, compilada e testada no Mac, em revisão; ícone no PR seguinte): fundação SwiftUI no molde do Review, janela da Bancada com imagem, originais em pasta nova por padrão, com Lixeira e sobrescrever como opção.
- Ambientes, depois da primeira fatia: trilho, os cinco recortes, receitas favoritas no trilho e janela pequena por ambiente (docs/briefs/ambientes.md).
- Ferramentas embutidas: ffmpeg LGPL para vídeo e os otimizadores sem perda de imagem.
- Depois, o resto das frentes 1 a 4 do brief de funções e, peça por peça, o que vem do oficinateste (receitas em src/data/recipes.ts).
