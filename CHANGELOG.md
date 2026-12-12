# Changelog: Prumo

Segue a regra "Versões" do painel-gestao.md do gestao: MAIOR.MENOR.CORREÇÃO, com 0.x antes do uso diário. Cada PR que muda o app acrescenta sua linha na versão em andamento (docs/decisoes.md). Datas são as dos merges na homologação.

## 0.3.0 (em andamento)

- O motor preserva as saídas homônimas e confere a versão lida antes de entregá-las. Remover localização também vale no lote misto de HEIC. Uma troca interrompida na Lixeira é conferida ao reabrir o app.
- Duas grafias do mesmo arquivo, como "Σ.jpg" e "ς.jpg", não ganham duas reservas de escrita. Em pendrive exFAT, uma queda no meio da cópia da saída é completada na reabertura, inclusive quando a saída mantém o nome do original. Um erro ambíguo do volume depois da troca não desfaz uma saída já publicada, e a Lixeira tenta de novo quando o arquivo continua no lugar.
- Vídeo por ffmpeg 9.1 LGPL embutido: raio-x de vídeo, receitas de telão em H.264 e MPEG-4, HDR do iPhone para SDR, um vídeo de cada vez na fila com progresso, e a mesma troca conferida com o original que a imagem usa (PR 24).
- A fila conta só os arquivos copiados como estão; o Pronto separa o que falhou do que ficou fora no raio-x, em caixas da altura do conteúdo, e diz quando nada ficou pronto.
- Se outra pasta ocupar o lugar da pasta de saída, o descarte do temporário preserva o arquivo de mesmo nome que estiver nela.

## 0.2.0 (07/12/2026)

- Ambientes: trilho de ícones com Bancada, Comprimir e Converter, receitas favoritas, janela pequena (⌥⌘2 e ⌥⌘3) e menu do Dock (PR 14).

## 0.1.0 (07/12/2026)

- Primeira fatia: Bancada com imagem, fundação do app e revisão dos originais (padrão pasta nova, com opções Lixeira e sobrescrever) (PR 8).
- Remover metadados pode manter só os campos técnicos do EXIF (PR 13, critério; entrou com o PR 8).
- Ícone Usinado no app (PR 10).
