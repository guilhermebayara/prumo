# Decisões: Prumo

O que foi decidido e ainda não existe no "a construir". Mais recente primeiro.

## 12/12/2026 (Gui, alvos grandes no arrasto)

- "Alvos grandes no centro durante o arrasto", linha 16 da tabela do quadro, entra na 1.0. Escolha do Gui: "b" (entram na 1.0). Durante o arrasto, o centro mostra cartões grandes com a Bancada, os ambientes e as favoritas; o trilho continua aceitando. Detalhe em docs/briefs/interface-1-0.md.

## 12/12/2026 (Gui, interface da 1.0)

Nas palavras do Gui:

> Resumo final das decisões de interface do Prumo para a 1.0, fechadas em 12/12. É referência de design para a construção.
> - Base, proposta A: fica a forma de 07/12 (trilho, barra lateral de lugares, centro, painel à direita). O painel aparece em todas as etapas. As etapas sobem para a linha do topo. A barra lateral ganha o progresso de cada lote, o pendrive ao vivo e Recentes. A janela pequena continua.
> - Da proposta B: a decisão de cada problema fica dentro do próprio grupo do raio-x. Uma barra de entrega embaixo do centro junta originais, saída e botão principal.
> - Tipografia: SF Pro na interface, SF Mono nos números, Fraunces na marca e nos títulos grandes.
> - Sobrescrever: confirmação numa folha do sistema, uma vez por lote. A Lixeira não pede.
> - Fim da fila em segundo plano: notificação, um salto do Dock e o glifo da barra de menus parado no centro. Com falha, a notificação diz quantos arquivos falharam.
> - Comum às duas propostas: tela vazia com um alvo só, sugestão de receita dentro do objeto de latão, padrões de Mac, as 12 microinterações e as 20 mudanças da tabela.
> Quadro: https://claude.ai/artifact/5KPQPFFxu4y3Qui6MsvwD7
> Proposta A: #page-a, peças da B: #page-b, movimento: #page-movimento, tabela: #page-mudancas (âncoras no mesmo link).
> O quadro não desenha a mistura de A com B: as duas peças aparecem nas telas da B.

- A tipografia substitui a da identidade Fio de latão de 07/12: saem Inter no texto e JetBrains Mono nos números, entram SF Pro e SF Mono. A Fraunces fica, agora só na marca e nos títulos grandes. Cores, sinais e ícone da identidade não mudam.
- A tabela do quadro tem linhas que só valem para a B. Pela escolha da A como base, ficam de fora as abas no lugar da barra lateral, o título que substitui a linha de etapas e a janela de 720 pt no lugar da janela pequena. "Alvos grandes no centro durante o arrasto", só da B, não foi citado e ficou em aberto (resolvido na entrada acima: entra).
- As 12 microinterações e as 20 mudanças por escrito, com o que entra na 1.0, em docs/briefs/interface-1-0.md.

## 10/12/2026 (Gui, Sobrescrever em pendrive exFAT)

- No exFAT, que não tem permuta atômica de arquivos, Sobrescrever no mesmo nome segue com rename e aceita a janela curta em que outro app salva exatamente esse nome no mesmo instante. Escolha do Gui: "A. Aceitar a janela curta". No APFS a troca usa permuta e devolve a foto de outro app. A alternativa recusada mandava o original à Lixeira do pendrive.

## 08/12/2026 (Gui, changelog)

- O Prumo mantém um CHANGELOG.md na raiz, em português, por versão. Escolha do Gui: "vamos manter um changelog também". Regra: cada PR que muda o app acrescenta sua linha na versão em andamento; a versão ganha data quando é fechada.

## 08/12/2026 (Gui, versão e série de nomes)

- Versão atual do Prumo: 0.2.0. Escolha do Gui: "1a". A primeira fatia conta como 0.1, os ambientes como 0.2, e o vídeo será a 0.3. Segue a regra "Versões" do painel-gestao.md do gestao (MAIOR.MENOR.CORREÇÃO, 0.x antes do uso diário).
- Série de nomes: pedras de construção (Granito, Ardósia, Mármore, Basalto e outras). Escolha do Gui: "2c". Só a versão MAIOR ganha nome, e a 1.0 é a primeira. Qual pedra é a 1.0 fica para depois.
- O campo de versão do projeto (MARKETING_VERSION no project.yml, hoje 0.1) ainda não acompanha: sobe para 0.2.0 em outro PR, anotado no "a construir".

## 07/12/2026 (Gui, trilho)

- Pendrive, Entrega e Compactar entram no trilho quando ganharem motor. Escolha do Gui no cartão: "Entram quando funcionarem". Os atalhos ⌘4 a ⌘6 ficam reservados para eles.

## 07/12/2026 (Gui, EXIF técnico)

- Com Remover metadados, a saída pode manter só os campos técnicos do EXIF, que o ImageIO grava sozinho (espaço de cor, medidas e resolução). Sai tudo que diz quem, onde ou com qual câmera. Escolha do Gui no cartão: "Só os campos técnicos". Vem do item 6 da revisão dos originais (PR 8).

## 07/12/2026 (Gui, ambientes)

Nas palavras do Gui:

> Ambientes do Prumo (07/12/2026). Navegação: trilho fino de ícones à esquerda da barra lateral de lugares, só no Prumo (o Review segue com a casca atual). O trilho troca o espaço inteiro: barra lateral e painel mostram só o que o ambiente pede. Ambientes: Bancada (geral), Comprimir, Converter, Pendrive, Entrega, Compactar, com ⌘1 a ⌘6. Receitas favoritas ficam no trilho abaixo dos ambientes: um clique abre o ambiente com a receita marcada, e soltar arquivos nela já põe na fila. Telão não é ambiente: MPEG-4 para telão é uma receita favorita no Converter. Ambiente é um recorte da Bancada com receita padrão. O lote é o mesmo objeto, ⌘1 leva para a Bancada sem perder nada, e ajustes feitos fora do recorte aparecem avisados. Ambientes podem se sobrepor (HEIC para JPEG está em Comprimir e em Converter): o foco organiza a tela e não limita o uso. Cada ambiente pode abrir em janela pequena (⌥⌘ e o número), sempre na frente. Referência: https://claude.ai/artifact/JFHpiELwsFhq5Db7rBa1m4, página Ambientes, linha A.

Pontos para a construção em docs/briefs/ambientes.md. Entra depois da primeira fatia.

## 07/12/2026 (Gui, ícone)

Texto do Gui, como ele escreveu:

> Ícone do Prumo: decidido em 07/12/2026, proposta A "Usinado"
> Link: https://claude.ai/artifact/LAaTpwaVu7jUhaEKsHkTeH#artboard-Usinado
> O prumo visto de cima, como peça torneada: disco de metal escovado champanhe sobre grafite, furo do fio no centro exato e quatro marcas de registro em volta (parentesco com a mira do Review). O metal do ícone é champanhe (#B9A47C) e o latão da interface (#D1A24E / #8E6418) não muda.
> Montado no Icon Composer: Downloads/entrega/usinado/Prumo.icon. Grupo Mira atrás (sem translucência); grupo Peça na frente com 1_disco a 5_furo em Mode Combined (sem translucência); fundo em degradê até #0A0A0B. Conferido em Default, escuro e Mono.
> Glifo da barra de menus: prumo.usinado.svg (modelo variável Ultralight, Regular e Black).
> Pendente: validar o glifo no app SF Symbols; ver o modo transparente sobre papel de parede real; renomear os grupos no .icon.

- O Prumo.icon entra no app em App/Recursos/Prumo.icon, no lugar do ícone provisório. Os grupos foram renomeados para Peça e Mira no próprio arquivo.

## 07/12/2026 (Gui, começar a construir)

- Primeira fatia (Gui, respostas "1a;2a;3a;4a"): fundação e janela da Bancada de verdade, só com imagem (otimização, HEIC para JPEG, raio-x e receitas de imagem). Vídeo e compactado vêm nas fatias seguintes.
- Motor de vídeo: ffmpeg embutido no app, em versão LGPL, com o codificador de hardware do Mac para H.264 e HEVC e o ffmpeg para MPEG-4 Part 2.
- Código comum com o Review: o Prumo copia o molde do Review agora, e um pacote comum sai quando os dois estiverem de pé. O Gui disse que dá para olhar o BFO e o Uai se for útil.
- Originais: o padrão é sempre pasta nova, sem mexer no original. Nas palavras do Gui: "mas opção de mover original pra lixeira ou de sobrescrever. por padrao sempre pasta nova". As duas opções pedem revisão de outra família antes do merge.
- O Prumo começa a ser construído agora, sem esperar o Review. Nas palavras do Gui: "merge feito. podemos começar a construir o prumo", depois do merge dos PRs 5 e 6. Muda a ordem anterior, "Review primeiro".
- A casca de Mac já foi decidida pelo Gui no Review e vale aqui por ser base comum: SwiftUI nativo, macOS 27 no mínimo, casca desenhada pelo app dentro do universo do Mac, menus do sistema, bilíngue em inglês e português do Brasil pelo idioma do sistema (docs/decisoes.md e docs/briefs/casca-mac.md do guilhermebayara/review).

## 07/12/2026 (Gui, conceito de telas)

Nas palavras do Gui:

> Prumo, conceito de telas (07/12). A base é a Bancada com toques das Estações: uma janela com a lista no centro e o painel de ajustes completos à direita, por arquivo e por grupo, pensada para power user. Arquivo avulso é caso de primeira classe e abre direto nos ajustes, com antes e depois. O raio-x é agrupado por motivo, e a linha de etapas no topo só indica onde o lote está. A barra lateral é feita de lugares: Na bancada e Destinos (pendrive ao vivo, Prontos, Cliente), e arrastar o lote para um destino entrega. As receitas ficam numa biblioteca em janela própria (⇧⌘R), e o histórico também (⌘Y). O editor de receita é um formulário com Avançado, e o comando ffmpeg fica recolhido por padrão. Um ajuste feito à mão vale só para o lote, e o histórico oferece salvá-lo como perfil. Link: https://claude.ai/artifact/JFHpiELwsFhq5Db7rBa1m4 (página Telas · Bancada)

Sobre a identidade, nas palavras do Gui: "é a proposta da página Telas · Bancada". Identidade escolhida: a proposta A, Fio de latão, a que a página Telas · Bancada aplica. O prumo como instrumento de ofício, com peso de latão no fio; ícone de prumo de latão sobre fundo azul-noite; latão (#D1A24E e #E8C27C) como cor de destaque; Fraunces nos títulos, Inter no texto e JetBrains Mono nos números. A proposta B, Linha de luz, fica de fora.

A tipografia desta entrada foi substituída em 12/12 (entrada "interface da 1.0"): SF Pro, SF Mono e Fraunces.

Resumo e pontos para a construção em docs/briefs/telas.md. Nada se constrói agora: o Review vem primeiro (mudou na entrada acima).

## 07/12/2026 (Gui, nome)

- O nome do app é Prumo. Nas palavras do Gui: "o nome será prumo". O repo passou de torno para guilhermebayara/prumo. Torno, que era o maior candidato, e Oficina, nome de trabalho, saem; as entradas abaixo ficam com os nomes da época.
- Identidade: o app tem comportamento de Mac, mas identidade própria, derivada do seu conceito, conversando com o Mac e com a suíte de apps (Review). O conceito visual e das telas está no projeto de chats.

## 07/12/2026 (Gui, funções do Torno)

- Escopo: as sete frentes do brief entram ("podemos seguir com tudo"). Detalhe em docs/briefs/funcoes.md.
- Telões: o foco é o codec. Resolução e formato ficam no export. Alguns aparelhos exigem MPEG-4, que o perfil precisa oferecer.
- A ordem continua: Review primeiro.

## 07/12/2026 (Gui, respostas às primeiras perguntas)

- Ordem: o Review vem primeiro; a Oficina espera ele avançar.
- Origem: o torno é o repo onde se constrói. O oficinateste foi a exploração. O coordenador decide, peça por peça, se faz do zero ou reaproveita algo do conceito; o critério é o melhor resultado final, nunca o menor esforço de código. Nas palavras do Gui: "melhor camimho aqui não é menor esforço de código e sim o que vai entregar melhor resultado final". Mesma decisão do Review. A pasta Torno do Mac é clone deste repo e não traz nada a mais.
- Meta da primeira versão, nas palavras do Gui: "ter funcionando, sem necessidade latente".
- Nome: Torno é o nome atual do projeto e, até agora, o maior candidato a nome final.
