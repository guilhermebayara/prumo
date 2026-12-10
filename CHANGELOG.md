# Changelog: Prumo

Segue a regra "Versões" do painel-gestao.md do gestao: MAIOR.MENOR.CORREÇÃO, com 0.x antes do uso diário. Cada PR que muda o app acrescenta sua linha na versão em andamento (docs/decisoes.md). Datas são as dos merges na homologação.

## 0.3.0 (em andamento)

- O motor preserva as saídas homônimas e confere a versão lida antes de entregá-las. Remover localização também vale no lote misto de HEIC. Uma troca interrompida na Lixeira é conferida ao reabrir o app.
- Em pendrive exFAT ou FAT, a saída toma o nome final por uma marca e só depois chega inteira; uma queda no meio não deixa mais metade do arquivo com o nome final, e a reabertura conclui sozinha.
- Vídeo por ffmpeg LGPL embutido (previsto, ainda sem PR).

## 0.2.0 (07/12/2026)

- Ambientes: trilho de ícones com Bancada, Comprimir e Converter, receitas favoritas, janela pequena (⌥⌘2 e ⌥⌘3) e menu do Dock (PR 14).

## 0.1.0 (07/12/2026)

- Primeira fatia: Bancada com imagem, fundação do app e revisão dos originais (padrão pasta nova, com opções Lixeira e sobrescrever) (PR 8).
- Remover metadados pode manter só os campos técnicos do EXIF (PR 13, critério; entrou com o PR 8).
- Ícone Usinado no app (PR 10).
