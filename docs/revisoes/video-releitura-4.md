# Revisão: quarta releitura do vídeo (só a pasta nova)

Para o Codex (Sol, esforço médio). A terceira releitura (`docs/revisoes/video-releitura-3.md`) achou três caminhos no item 1. Dois eram da pasta nova e foram corrigidos. O terceiro, Sobrescrever sem permuta (exFAT), já é risco aceito pelo Gui em `docs/decisoes.md` (10/12/2026, "Sobrescrever em pendrive exFAT": no exFAT, Sobrescrever no mesmo nome segue com rename e aceita a janela curta); não entra nesta lista.

1. **Pasta nova com a saída mexida.** Em `Gravacao.publicar`, se o arquivo publicado não tem o tamanho conferido, a saída sai pelo nome que a tarefa acabou de criar com exclusividade, também quando a cópia do exFAT gerou um inode novo; se o `unlink` não tirar a saída, o erro é `.trocaIncerta` com o caminho dela. Repita `temporarioZeradoNaCopiaExclusivaDaPastaNova` e `temporarioZeradoComUnlinkRecusadoNaPastaNova` (o segundo agora deve esperar `.trocaIncerta`).

Responda com uma tabela (item, "confere" ou "não confere", porquê em uma frase) e, para "não confere", o caminho exato e um teste que falha. No fim, diga se recomenda o merge do PR 24, considerando as releituras anteriores e o risco aceito acima.
