Codex · GPT-6.2 Sol · High · pesquisa com perguntas e formato de entrega dados, mas um erro de licença ou de assinatura custa caro e só aparece tarde; o Astra não traz ganho com o método já fechado.

# Prompt: como embutir o ffmpeg e os otimizadores sem perda

Para colar no Codex, no Mac, dentro do clone de guilhermebayara/prumo. Pode rodar ao mesmo tempo que os outros dois prompts, numa worktree própria (`git worktree add ../prumo-ferramentas origin/homologacao`).

---

Você vai pesquisar e escrever um documento técnico para o Prumo, um app de Mac em SwiftUI que converte imagem e vídeo em lote por receitas. Leia antes o `CLAUDE.md`, o `docs/decisoes.md` (entrada de 07/12 sobre o motor de vídeo), o `docs/briefs/funcoes.md` e o `project.yml`. Escreva em português. Sem travessão e sem a construção "não é x, é y".

## O que já está decidido (não reabra)

- Vídeo: ffmpeg embutido no app, em versão LGPL, com o codificador de hardware do Mac (VideoToolbox) para H.264 e HEVC, e o codificador do próprio ffmpeg para MPEG-4 Part 2, que alguns telões de LED exigem.
- Imagem: otimização sem perda de verdade, no lugar do ImageOptim que o Gui usa hoje. A conversão em si (HEIC para JPEG, redimensionar, WebP) já é feita pelo ImageIO e fica como está.
- macOS 27 no mínimo. Hoje o app é assinado só localmente (`CODE_SIGN_IDENTITY: '-'`, hardened runtime ligado) e roda no Mac do Gui; não há conta de desenvolvedor configurada no projeto.
- Nada de interface aqui: o documento não desenha tela nem propõe layout.

## Perguntas

1. **Licença do ffmpeg.** Quais flags de `configure` garantem um build só LGPL (sem `--enable-gpl` e sem `--enable-nonfree`), e quais bibliotecas ficam de fora por isso (libx264, libx265, fdk-aac e outras). O que entra no lugar delas para H.264, HEVC e AAC no Mac. Diga as obrigações da LGPL 2.1 para um app fechado: aviso de licença, oferta do código-fonte com as nossas flags, e o que muda entre ligar as bibliotecas (`libavcodec.dylib` e afins) ao app ou chamar o executável `ffmpeg` como processo separado. Recomende um dos dois para o Prumo, com o motivo.
2. **Build.** Passo a passo reproduzível para compilar o ffmpeg LGPL para o Mac do Prumo, num script que caiba em `Ferramentas/` do repo. Confirme se o macOS 27 ainda roda em Mac Intel; se não, o build é só arm64 e não precisa de binário universal. Versão estável do ffmpeg a usar, com o link da página de lançamentos. Tamanho aproximado do resultado.
3. **Dentro do app.** Onde o binário ou as bibliotecas ficam no pacote (`Contents/Helpers`, `Contents/Frameworks` ou outro), como assinar com hardened runtime, quais entitlements são necessários (se algum), e o que muda se um dia o app passar a usar Developer ID com notarização ou entrar na App Store com sandbox. Diga se a App Store aceita um app com ffmpeg LGPL e qual é o risco.
4. **Flags recomendadas para vídeo.** Para cada caso, a linha de comando completa do ffmpeg e o porquê de cada flag: H.264 por VideoToolbox para Instagram e para telão (taxa de bits ou qualidade, perfil, nível, `yuv420p`, `+faststart`); HEVC por VideoToolbox; MPEG-4 Part 2 para telão que só aceita ele (`-c:v mpeg4`, qualidade, `-vtag xvid` quando o aparelho pede). Os problemas que o brief de funções lista: HEVC do iPhone, HDR e 10 bits para SDR 8 bits, taxa de quadros variável para fixa, rotação só em metadado, áudio para AAC 48 kHz. Para cada um, como detectar com `ffprobe` e como corrigir.
5. **Otimizadores de imagem sem perda.** Compare as ferramentas candidatas para PNG, JPEG, GIF, WebP e SVG: por exemplo oxipng, zopflipng, ECT, jpegtran do libjpeg-turbo ou do mozjpeg, gifsicle, cwebp e svgo. Para cada uma: licença (aponte as GPL, que pedem cuidado num app fechado), se compila como executável nativo arm64 sem depender de Node ou Python, se é de fato sem perda, ganho típico em relação ao que o ImageIO grava, e se remove metadados por padrão (isso importa: com "Manter metadados" a otimização não pode tirar EXIF, e com "Remover" não pode deixar). Recomende um conjunto mínimo que cubra o que o ImageOptim faz hoje.
6. **Como o motor chama as ferramentas.** Recomende o jeito de rodar um processo externo a partir do Swift com cancelamento e progresso (por exemplo `Foundation.Process` ou `Subprocess`), lendo o progresso do ffmpeg por `-progress pipe:1`. Diga como garantir que a saída do processo vai para um temporário e só depois entra no fluxo de gravação do Prumo (`Fontes/Motor/Gravacao.swift`), sem que a ferramenta externa escreva perto do original.

## Fontes

Cite o link de cada afirmação sobre licença, App Store e assinatura, de preferência a fonte primária: ffmpeg.org/legal.html, o texto da LGPL 2.1, as diretrizes da App Store, a documentação da Apple sobre assinatura e notarização, e o repositório de cada ferramenta. Separe o que é fonte do que é opinião sua. Onde não achar fonte firme, diga isso em vez de supor.

## Entrega

- Branch `tst-ferramentas-embutidas` a partir de `origin/homologacao`.
- Um arquivo só: `docs/briefs/ferramentas-embutidas.md`. Não crie script nem mude código; o script do item 2 vai como bloco de código dentro do documento.
- Comece o documento com um resumo de meia página: o que recomenda para o ffmpeg, o conjunto de otimizadores, e o que precisa de decisão do Gui (por exemplo, se um dia vai para a App Store). Depois, uma seção por pergunta, na ordem acima.
- PR com squash para `homologacao`, título "Brief das ferramentas embutidas". Não faça o merge. Comece o corpo com a tabela "O quê | Onde ver", com o endereço completo do documento no GitHub.
