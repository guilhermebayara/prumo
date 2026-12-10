# Revisão: segunda releitura do vídeo

Para colar no Codex (Sol, esforço médio) ou no Antigravity (Neon, médio). A revisão comenta no PR 24 (branch `tst-video` de guilhermebayara/prumo). Lista fechada: só os itens abaixo, todos correções da releitura anterior (prompt em `docs/revisoes/video-releitura.md`, resposta no comentário do PR). Achado fora dela entra como observação no fim, sem peso de bloqueio.

## Contexto

A releitura anterior apontou cinco itens. As correções estão nos commits a5b0b94, ea80176, e316d46 e b61e2a7. A branch agora traz também a homologação com os PRs 20, 19 e 23 já integrados, e o passo 4 da imagem e do vídeo é `Gravacao.publicar`.

## Lista fechada

1. **Item 2, temporário mudado.** A imagem e o vídeo anotam a versão do temporário (`VersaoDoArquivo`) depois de copiar as datas e antes de conferir; a conferência e a assinatura só valem se a versão não mudou; `publicar` confere de novo antes de mexer no original e, na Lixeira, de novo antes de mandar o original para lá. Diga se o vídeo de 0 bytes do teste anterior, ou qualquer outra mudança no temporário entre a conferência e a troca, ainda chega a ser publicado. Teste: `temporarioMudado`.
2. **Item 4, Parar antes da troca.** No vídeo, `Parada.valeAntesDaTroca` fica ligada durante `publicar`. `Disco.real.trocar` confere `Parada.pedida` depois do `copyfile` e antes do `renamex_np`; `paraLixeiraEmSerie` confere antes de cada tentativa. Diga se cancelar na entrada de `Disco.trocar` ou da Lixeira ainda muda o original, e se a imagem continua terminando a troca que começou. Testes: `pararNaTroca`, `pararNaLixeira`.
3. **Item 8, ffprobe com GPL.** O script e a fase "Conferir ffmpeg no app" aplicam as mesmas regras às duas ferramentas (sem GPL, LGPL 3 ou nonfree, versão 9.1 no script) e exigem que as linhas de configuração das duas sejam iguais. Repita o par do teste anterior (ffprobe 8.1.2 com GPL).
4. **Item 3, parcial em outra pasta.** `Temporario.descartar` apaga pelo descritor e, se o caminho já não leva à pasta do descritor, também pelo caminho, pelo nome com UUID. O vídeo só confere se `noLugar` for verdade. Diga se o cenário da pasta trocada antes de o ffmpeg criar a saída ainda deixa sobra, e se o apagar pelo caminho pode alcançar um arquivo que não seja desta gravação. Testes: `parcialNaPastaQueTomouOLugar`, `pastaRenomeada`.
5. **Item 5, original editado.** Em toda saída antes de `publicar`, o erro devolvido é `.paradoNoMeio` se houve Parar, `.originalMudou` se a versão do original mudou e só então o erro que apareceu. Teste: `originalEncurtado`.

## Como responder

Uma tabela com item, "confere" ou "não confere", e o porquê em uma frase. Para cada "não confere", o caminho exato (arquivo, linha, sequência) e, se der, um teste que falha.
