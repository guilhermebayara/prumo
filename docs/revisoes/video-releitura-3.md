# Revisão: terceira releitura do vídeo

Para o Codex (Sol, esforço médio). Lista fechada com os dois itens que a segunda releitura (`docs/revisoes/video-releitura-2.md`) deixou sem conferir e que foram corrigidos. O item 3 da segunda releitura ficou para depois, de propósito: só acontece se outro processo criar um arquivo com o nome escondido e aleatório (UUID) do temporário.

1. **Temporário mudado dentro da operação.** Em `Gravacao.publicar`, depois de mover ou trocar, o arquivo publicado tem de ter o tamanho conferido (`publicadoConfere`). Se não tiver: na pasta nova, a saída sai se ainda for o inode da tarefa; no Sobrescrever com permuta, o original volta do caminho do temporário; na Lixeira, a saída volta para o temporário e o original sai da Lixeira. Diga se o vídeo zerado dentro de `Disco.mover` ou `Disco.trocar` ainda fica publicado em algum modo e se a volta pode deixar o original fora do lugar sem erro. Teste: `temporarioZeradoNaTroca`.
2. **Parar que já chegou.** `converterVideo` devolve `.paradoNoMeio` antes da reserva, da pasta nova que falta e do temporário quando a tarefa já foi cancelada. Teste: `pararQueJaChegou`.

Responda com uma tabela (item, "confere" ou "não confere", porquê em uma frase) e, para cada "não confere", o caminho exato e um teste que falha. No fim, diga se recomenda o merge do PR 24.
