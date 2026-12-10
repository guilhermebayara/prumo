Codex · GPT-6.2 Sol · Medium · releitura de correções contra lista fechada, com os casos já escritos como testes.

# Releitura: correções do motor de lote do Prumo (PR 23)

O Prumo é um app de Mac meu, em Swift, que converte fotos em lote. Este pedido é uma revisão de corretude: quero saber se alguma situação comum faz o app perder ou estragar uma foto do usuário. Rode no Mac, dentro do clone de guilhermebayara/prumo, na branch `tst-colisao-atomica`.

A primeira revisão está em `docs/revisoes/colisao-atomica.md` e nos comentários do PR 23. Esta é a releitura das correções. Lista fechada: só os itens abaixo. Outro achado entra como observação no fim. Comente no PR 23, um comentário por item, com "confere" ou "não confere". Não mude código nem teste na branch.

Escreva em português. Sem travessão e sem a construção "não é x, é y".

## O que mudou desde `09326bd`

- Em pendrive exFAT, a saída é copiada por um arquivo novo criado com `O_EXCL` (`Disco.copiarComExclusividade`). Se o app fechar no meio da cópia, a próxima abertura termina a cópia (`Recuperacao.completar`). Isso só acontece quando o arquivo no destino tem exatamente o começo dos bytes da saída conferida e o original já está na Lixeira.
- O app reserva cada original pelo nome e pelo arquivo em si, com volume e inode (`Reservas.usar`). O nome é comparado sem distinguir caixa, com `NomesDeSaida.chave`, para que "Σ.jpg" e "ς.jpg" contem como o mesmo nome.
- Se o disco devolver erro depois de a saída já estar no lugar, o app confere os bytes pela assinatura e mantém a saída (`Gravacao.converter` e `moverParaNomeLivre`).
- A ida para a Lixeira é feita uma de cada vez e tenta de novo enquanto a foto continua no lugar (`Disco.paraLixeiraEmSerie`).

## Lista fechada

1. **Duas tarefas na mesma foto.** Rode `reservaDeEscritaRespeitaACaixaDoVolume` no APFS e numa imagem exFAT descartável. Existe algum par de nomes que aponte para a mesma foto no disco e receba duas reservas? Se existir, a foto do usuário pode ser perdida?
2. **Gravação só no que o app criou.** Quando a gravação dá certo, o app escreve ou renomeia apenas arquivos que ele mesmo criou nesta tarefa? A limpeza depois de uma falha no exFAT remove o arquivo pelo caminho, logo depois de conferir que é o mesmo que o app abriu. Esse intervalo é maior do que o do PR 20?
3. **Erro do disco depois da gravação.** Rode `erroDepoisDaPublicacao` nos dois modos. A conferência por assinatura pode aceitar como saída um arquivo que não veio desta tarefa?
4. **App fechado no meio da cópia.** Rode `quedaDuranteCopia` nos oito casos, no APFS e no exFAT. `completar` pode acrescentar bytes a um arquivo que não é a saída desta tarefa? O que acontece se o app fechar durante o próprio `completar`?
5. **Estabilidade.** Rode `ColisaoParalelaTestes` 50 vezes no APFS e 40 num exFAT recém-montado, com `PRUMO_VOLUME_DE_TESTE`. Informe quantas rodadas passaram inteiras. Se aparecer `.lixeiraFalhou`, traga o erro do sistema por trás dele.

## Como responder

Para cada item: confere ou não confere, com o trecho de código. Quando não confere, mande um caso em Swift Testing que reproduz. Diga o estrago em uma linha: perde foto, deixa o original fora do lugar, deixa arquivo escondido ou só troca o nome.
