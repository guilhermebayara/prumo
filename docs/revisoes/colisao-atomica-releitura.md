Codex · GPT-6.2 Sol · Medium · releitura das correções contra a lista fechada da primeira rodada; o mecanismo novo é pequeno e os casos já viraram testes.

# Releitura: correções da revisão do PR 23

Para colar no Codex, no Mac, dentro do clone de guilhermebayara/prumo, na branch `tst-colisao-atomica`. A primeira rodada está em `docs/revisoes/colisao-atomica.md` e nos comentários do PR 23. Lista fechada: só os itens abaixo. Achado fora dela entra como observação no fim, sem peso de bloqueio. Comente no PR, um comentário por item, com "confere" ou "não confere". Não mude código nem teste na branch.

Escreva em português. Sem travessão e sem a construção "não é x, é y".

## O que mudou desde `09326bd`

- A publicação com marca saiu. Em volume sem `RENAME_EXCL`, a saída volta a ser copiada pelo descritor criado com `O_EXCL` (`Disco.copiarComExclusividade`). Uma queda no meio deixa no nome final o começo dos bytes conferidos, e `Recuperacao.completar` termina a cópia pelo mesmo descritor, só quando o destino é exatamente um prefixo do temporário conferido e o original já foi para a Lixeira.
- `Reservas.usar` reserva o original pelo nome e pela identidade (volume e inode). A chave de nome dobra a caixa com `NomesDeSaida.chave`, que leva "Σ" e "ς" a "σ"; `livre` e `mesmoNome` usam a mesma dobra. `usar` agora também recebe `VersaoDoArquivo`.
- Erro devolvido depois da troca: com Lixeira, `converter` confere se o temporário saiu e o destino tem a assinatura dos bytes conferidos antes de devolver o original; com Pasta nova e cópia intacta, `moverParaNomeLivre` faz a mesma conferência.
- A Lixeira roda em série (`Disco.paraLixeiraEmSerie`) e tenta até três vezes, só enquanto o arquivo continua no lugar.

## Lista fechada

1. **Item 1 da primeira rodada.** Rode `reservaDeEscritaRespeitaACaixaDoVolume` no APFS e no exFAT. Procure outro par de nomes que o volume resolva para o mesmo arquivo e que a chave e a identidade deixem passar.
2. **Itens 2 e 4.** Confira que nenhum caminho de sucesso escreve ou renomeia por caminho sobre um arquivo que não foi criado pela própria publicação. A remoção depois de falha continua por caminho, logo depois de conferir a identidade do descritor; diga se essa janela é maior do que a do PR 20.
3. **Item 3.** Rode `erroDepoisDaPublicacao` nos dois modos. Procure um caso em que a conferência por assinatura aceite como saída um arquivo que esta tarefa não publicou.
4. **Item 5.** Rode `quedaDuranteCopia` nos oito casos, no APFS e no exFAT. Diga se `completar` pode estender um arquivo alheio, e o que acontece se a queda ocorrer durante o próprio `completar`.
5. **Item 7.** Rode `ColisaoParalelaTestes` 50 vezes no APFS e 40 no exFAT recém-montado, com `PRUMO_VOLUME_DE_TESTE`. Informe as rodadas inteiras e, em falha, o erro do sistema por trás de `.lixeiraFalhou`.

## Como responder

Para cada item: confere ou não confere, com o trecho de código e, quando não confere, um caso que reproduz em Swift Testing. Diga o tamanho do estrago em uma linha.
