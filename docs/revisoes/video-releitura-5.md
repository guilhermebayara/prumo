# Revisão: quinta releitura do vídeo (pasta nova sem apagar)

Para o Codex (Sol, esforço médio). A quarta releitura (`docs/revisoes/video-releitura-4.md`) mostrou que apagar a saída mexida da pasta nova pode apagar um arquivo de outro app que tomou o nome. Agora nada é apagado nesse caso: o original não mudou, e o erro `.saidaNaoConfere` diz o caminho do arquivo que não confere. Sobrescrever sem permuta no exFAT segue fora da lista (risco aceito pelo Gui em `docs/decisoes.md`, 10/12/2026).

1. **Pasta nova sem apagar.** Em `Gravacao.publicar`, ramo `.pastaNova`, confira que nenhum caminho apaga ou move um arquivo depois de publicado, e que o erro aponta a saída. Repita `pastaNovaPreservaArquivoQueOcupouODestinoAposPublicar` e os dois reprodutores da rodada anterior, ajustados para o novo erro.

Responda com uma tabela (item, "confere" ou "não confere", porquê em uma frase) e, para "não confere", o caminho exato e um teste que falha. No fim, diga se recomenda o merge do PR 24, considerando as releituras anteriores e o risco aceito.
