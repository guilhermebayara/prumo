# Prumo

App de Mac para trabalho em lote com imagem, vídeo e compactado, por receitas, local e bilíngue: inglês e português do Brasil, pelo idioma do sistema. SwiftUI nativo, no molde do Review (base comum; docs/decisoes.md).

Esta primeira versão trata imagem: raio-x por motivo, receitas (Memórias, @bsurda, HEIC para JPEG), ajustes à mão por lote, arquivo avulso com antes e depois, e os originais em pasta nova por padrão, com Lixeira e sobrescrever como opção. Vídeo, compactado, pendrive e entrega ao cliente vêm nas próximas fatias (docs/painel.md).

## Onde fica cada coisa

```
App/               o app (SwiftUI), gerado pelo XcodeGen a partir do project.yml
  Janela/          a Bancada: linha do topo, barra lateral de lugares, linha de etapas, moldura
  Bancada/         modelo (lotes e arquivos), chegada, leitura e sugestão, raio-x, painel de
                   ajustes, avulso com antes e depois, fila e pronto
  Visual/          cores e peças da identidade Fio de latão (docs/briefs/telas.md)
  Recursos/        ícone, latão como cor de destaque, Fraunces (OFL) e o catálogo de textos
                   (Localizable.xcstrings), em português com o inglês ao lado
Fontes/Regras      funções puras: formatos, receitas, raio-x, nomes de saída, números e textos
                   nos dois idiomas
Fontes/Motor       ImageIO e arquivos: ficha técnica, codificação, gravação com cuidado dos
                   originais e a fila em paralelo
Testes/            RegrasTestes (rodam em qualquer lugar) e MotorTestes (só no Mac: gravam em
                   pastas temporárias e usam a Lixeira)
Package.swift      os módulos, de que o app depende
project.yml        o projeto do Xcode, pelo XcodeGen
```

## Compilar e testar

Precisa do Xcode e do XcodeGen (`brew install xcodegen`). O projeto do Xcode é gerado e não vai para o Git.

```bash
xcodegen generate
```

```bash
xcodebuild -project Prumo.xcodeproj -scheme Prumo -configuration Debug -derivedDataPath build build
```

O Prumo Debug sai em `build/Build/Products/Debug/Prumo Debug.app`.

Testes dos módulos, pelo pacote, sem compilar o app:

```bash
swift test --scratch-path build/pacote
```

## Os originais

O padrão é pasta nova: a saída vai para "Prontos" ao lado do lote, e o original não muda. Mover para a Lixeira e sobrescrever são escolhas do lote, no painel de ajustes. Em qualquer escolha, o original só muda depois que a saída existe gravada e conferida (Fontes/Motor/Gravacao.swift). Este é o ponto de erro caro do app e passa pela revisão de outra família (docs/revisoes/originais.md).
