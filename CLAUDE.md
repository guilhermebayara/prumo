# Prumo

App de Mac para trabalho em lote com imagem, vídeo e arquivo compactado, por receitas (por exemplo: fotos do Memórias, imagens do site da @bsurda). O repo oficial é guilhermebayara/prumo (antes torno; o nome de trabalho do produto era Oficina). PDF é do Review (guilhermebayara/review), outro app.

As regras comuns estão em https://github.com/guilhermebayara/gestao (painel-gestao.md e ferramentas.md). As regras deste repositório valem sobre as de lá.

## Base comum com o Review (Gui, 07/12)

Prumo e Review são apps separados com base comum: casca de Mac, adaptador de arquivos e visual. Juntar os dois, ou mudar o que é comum, só com o Gui.

## De onde parte

- Este repo (guilhermebayara/prumo) é o oficial; a construção acontece aqui (Gui, 07/12). O nome do app é Prumo (Gui, 07/12); Torno e Oficina ficaram para trás.
- Conceito em guilhermebayara/oficinateste (local em ~/Developer/oficinateste): protótipo feito no Antigravity em 06/12, app web em Vite e React com fila, receitas editáveis exportáveis em JSON, histórico e visual inspirado no macOS. As receitas iniciais estão em src/data/recipes.ts. Há também a branch cursor/torno-v1-1-hardening, de um teste no Cursor.
- O oficinateste foi a exploração. Fazer do zero ou reaproveitar algo de lá é decisão do coordenador, pelo melhor resultado final e nunca pelo menor esforço de código (Gui, 07/12, mesma regra do Review). A pasta local do Mac é clone deste repo.
- Issue antiga GUI-333 no Linear, só leitura.
- Casca de Mac: SwiftUI nativo, comum com o Review (docs/briefs/casca-mac.md de lá), copiada do molde do Review até sair um pacote comum (docs/decisoes.md).

## Fluxo

- Branch de homologação: `homologacao`. Cada trabalho nasce dela em `tst-<assunto>`, abre PR com squash para a homologação e para. O merge é do Gui. Produção (`main`) por fast-forward em rodadas. Nunca force push.
- O PR traz o relatório com a tabela "O quê | Onde ver", com endereços completos.
- Ação depois da receita que mexe nos originais (apagar, mover, sobrescrever) e remoção de metadados são caso de erro caro que não aparece na tela: pede o par de olhos de outra família (painel-gestao.md do gestao), com o prompt em docs/revisoes/<assunto>.md.
- Cada achado é pesado pela seção "Peso de cada achado" do painel-gestao.md: ação imediata, trava o que vem depois, espera.
- Compilar, rodar e testar no Mac: sessão do Claude Code pelo Remote Control, que o Gui inicia com `claude rc` na pasta do repo.

## Onde fica cada coisa

- Painel: docs/painel.md (situação, decisões que pesam agora, pendências do Gui, a construir). Abaixo de uns 8 KB, sem histórico.
- Decisões: docs/decisoes.md. Item grande ganha brief em docs/briefs/.
- O Linear está em teste e só leitura desde 07/12: nenhuma issue nova.

## Escrita

- Sempre em português. Sem travessão, sem a construção "não é x, é y", sem grupos de três para dar ritmo, nas respostas, nos documentos, nos commits e nos PRs. Texto que o Gui escreveu fica como ele escreveu.
- Segredos, tokens e e-mails de verdade nunca entram em repositório, commit, log ou relatório.
