# Revisão: sexta releitura do vídeo (diagnóstico da pasta nova)

Para o Codex (Sol, esforço médio). A quinta releitura (`docs/revisoes/video-releitura-5.md`) achou um diagnóstico errado: um rename que publica a saída zerada e devolve erro (ETIMEDOUT) dava `.naoGravou` sem o caminho. Agora `moverParaNomeLivre`, quando o temporário sumiu e o destino é o mesmo inode mas os bytes não conferem, lança `.saidaNaoConfere` com o caminho, sem apagar nada; `publicar` e as cópias intactas repassam o erro. Sobrescrever sem permuta no exFAT segue fora (risco aceito em `docs/decisoes.md`, 10/12/2026).

1. **Diagnóstico do rename ambíguo.** Repita `pastaNovaApontaSaidaZeradaQuandoRenameConcluiMasRetornaErro` e o teste da suíte `renameQuePublicaEDevolveErro`. Confira que nada é apagado nesse caminho e que a imagem e a cópia intacta não mudam de comportamento quando os bytes conferem.

Responda com uma tabela (item, "confere" ou "não confere", porquê em uma frase) e, para "não confere", o caminho exato e um teste que falha. No fim, diga se recomenda o merge do PR 24, considerando as releituras anteriores e o risco aceito.
