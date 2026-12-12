# Painel: Prumo

Quem escreve aqui é o coordenador do Prumo. Regras em CLAUDE.md.
Atualizado: 12/12/2026 (descarte do temporário, PR 30).
Versão atual: 0.2.0. Série de nomes das versões MAIOR: pedras de construção (a 1.0 é a primeira com nome, ainda sem pedra escolhida).

## Situação

- Entrou como produto em 07/12 (código OFI no projetos.md do gestao). Antes era exploração fora do fluxo (GUI-333).
- Repo oficial guilhermebayara/prumo (renomeado de torno). O oficinateste, feito no Antigravity em 06/12, foi a exploração; o que reaproveitar de lá o coordenador decide pelo melhor resultado final.
- Nome fechado: Prumo (Gui, 07/12). Identidade escolhida: Fio de latão. Ícone escolhido: Usinado, montado no Icon Composer (docs/decisoes.md). Conceito de telas escolhido: a Bancada com toques das Estações (docs/briefs/telas.md; artefato https://claude.ai/artifact/JFHpiELwsFhq5Db7rBa1m4, página Telas · Bancada).
- Ambientes decididos (07/12): trilho de ícones à esquerda com Bancada e cinco ambientes focados, mais receitas favoritas (docs/briefs/ambientes.md; mesmo artefato, página Ambientes, linha A).
- Construção liberada pelo Gui em 07/12, depois do merge dos PRs 5 e 6, sem esperar o Review.
- Interface da 1.0 fechada em 12/12: proposta A com duas peças da B, tipografia SF (docs/briefs/interface-1-0.md; quadro https://claude.ai/artifact/5KPQPFFxu4y3Qui6MsvwD7).

## Decisões que pesam agora

- Imagem, vídeo e compactado em lote por receitas. PDF fica no Review. Os dois são apps separados com base comum (casca de Mac, adaptador de arquivos, visual); juntar só com o Gui (07/12).
- Escopo em sete frentes, de perfis de tela a entrega ao cliente; nos telões o foco é o codec, com MPEG-4 para os aparelhos que pedem (docs/briefs/funcoes.md, 07/12).
- Ambientes: cada um é um recorte da Bancada com receita padrão, sobre o mesmo lote; o trilho é só do Prumo e o Review segue com a casca atual (docs/briefs/ambientes.md, 07/12).
- Telas: janela única com lista no centro e ajustes à direita, para power user; barra lateral de lugares, com Destinos que entregam o lote ao arrastar; receitas e histórico em janelas próprias (docs/briefs/telas.md, 07/12).
- Interface da 1.0 (12/12): forma de 07/12 com painel em todas as etapas, etapas na linha do topo, barra lateral com progresso, pendrive ao vivo e Recentes; da B, a decisão dentro do grupo do raio-x, a barra de entrega embaixo do centro e os alvos grandes no centro durante o arrasto. SF Pro e SF Mono na interface, Fraunces na marca e nos títulos grandes, no lugar do Inter e do JetBrains Mono de 07/12. Sobrescrever com folha do sistema uma vez por lote (docs/briefs/interface-1-0.md).
- Casca de Mac comum com o Review, decidida lá: SwiftUI nativo, macOS 27 no mínimo, casca desenhada pelo app, bilíngue (docs/decisoes.md).
- Do zero ou reaproveitando o conceito, pelo melhor resultado final; meta da primeira versão "ter funcionando, sem necessidade latente" (docs/decisoes.md).

## Pendências do Gui

- Validar o glifo da barra de menus (prumo.usinado.svg) no app SF Symbols.
- Ver o ícone no modo transparente sobre um papel de parede real.

## A construir

- Motor de lote revisado na homologação (PRs 20, 19 e 23, 10/12): reserva do nome final e do original por nome e identidade, cópia exclusiva no exFAT com retomada na reabertura, permuta no Sobrescrever do APFS. Duas revisões do Codex tratadas; 92 testes no APFS e 10 rodadas inteiras em exFAT no Mac. No exFAT, Sobrescrever no mesmo nome aceita a janela curta (Gui, 10/12, docs/decisoes.md).
- Vídeo para telão na homologação (PR 24, 10/12): ffmpeg 9.1 LGPL dentro do app, raio-x de vídeo, receitas Telão em H.264 e em MPEG-4, HDR do iPhone para SDR, um vídeo de cada vez na fila, e o mesmo passo 4 da imagem. Seis rodadas do Codex até recomendar o merge; 137 testes no Mac. Conferido no app do Mac com clipes de teste (PR 26).
- Descarte do temporário na homologação (PR 30, 12/12): a gravação cria o temporário com exclusividade pela pasta aberta, o ffmpeg escreve nele por descritor e o descarte só apaga a entrada com o volume e o inode do que criou. 142 testes no Mac. Esperam, com uma linha cada:
  - Entre a conferência da identidade e o unlinkat ainda há um instante em que um substituto do mesmo nome seria apagado; exige outro processo que saiba o nome aleatório e troque o arquivo nesse instante, e o macOS não tem remoção condicionada à identidade.
  - A cópia intacta passou de copyItem para fcopyfile, que não clona no APFS: arquivo grande copiado como está ocupa espaço e tempo de cópia. Volta a clonar com fclonefileat quando a cópia intacta for mexida.

- Subir o MARKETING_VERSION do project.yml de 0.1 para 0.2.0, em PR próprio (decidido em 08/12).
- Primeira fatia na homologação (PRs 8 e 10, 07/12): Bancada com imagem e o ícone Usinado, com a revisão dos originais corrigida e 58 testes passando no Mac.
- Ambientes na homologação (07/12): trilho com Bancada, Comprimir e Converter, receitas favoritas, janela pequena (⌥⌘2 e ⌥⌘3) e menu do Dock. Pendrive, Entrega e Compactar entram no trilho quando ganharem motor (Gui, 07/12). Conferidos no Mac pelo Gui em 07/12, arrastos e menu do Dock incluídos.
- Interface da 1.0 (docs/briefs/interface-1-0.md), em fatias: tela vazia com um alvo só, painel em todas as etapas e etapas no topo, decisão no grupo, barra de entrega e alvos grandes no arrasto, sugestão no objeto de latão, padrões de Mac, lote grande, aviso de fim e de erro, folha de Sobrescrever (pede revisão de outra família), as 12 microinterações e a troca para SF. A barra de entrega, a decisão no grupo e os alvos grandes não têm tela desenhada na forma da A: conferir no Mac com o Gui antes do merge.
- Ferramentas embutidas: os otimizadores sem perda de imagem (o ffmpeg já entrou com o PR 24).
- Depois, o resto das frentes 1 a 4 do brief de funções e, peça por peça, o que vem do oficinateste (receitas em src/data/recipes.ts).
- Referência, sem decisão nem data (Gui, 10/12): ideias tiradas de um conversor universal de arquivos de outra pessoa (https://claude.ai/artifact/VYTNG7sxfM26e9qhHxCCxF), para consultar quando a frente correspondente chegar.
  - Prévia do próprio arquivo em cada formato antes de salvar, que caberia na Bancada como comparação de saída de uma receita.
  - Conversão em dois passos por um formato comum quando não há caminho direto (por exemplo HEIC para PNG para PDF).
  - Segundo conversor automático quando o primeiro não lê o arquivo, como o ffmpeg cobrindo o que o ImageIO recusa.
  - Tela de licenças com os scripts de build, que o LGPL do ffmpeg vai pedir; liga com o brief das ferramentas embutidas (docs/prompts/ferramentas-embutidas.md).
  - Fica de fora o visual de pôster por formato, porque destoa do Fio de latão.
