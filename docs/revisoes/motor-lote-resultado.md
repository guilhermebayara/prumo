# Revisão do motor de lote

Os achados abaixo descrevem a base revisada. Os resultados após a correção estão em [Verificação da correção](#verificação-da-correção).

**Corrigir antes do vídeo (0.3).** Duas conversões conseguiram devolver sucesso com a mesma URL e deixar uma única foto em Prontos. Duas conversões do mesmo original passaram pela última conferência de identidade e anunciaram resultados incompatíveis no mesmo caminho. Na entrega com “Remover”, reproduzi GPS em uma cópia marcada como pronta. Os itens 2, 3 e 10 mostram as reproduções.

Base `a95c874` de `homologacao`. Testei em macOS 27.0.1, arm64, Swift 6.4.2. Os 64 testes existentes passaram em uma cópia local com `swift test --scratch-path build/pacote`. Usei imagens descartáveis de FAT32, exFAT e APFS com distinção de caixa, além do APFS local. SMB e iCloud são análise de código e de contrato. Os ensaios de interrupção registram o estado entre chamadas. Não foi necessário desligar o Mac.

Os blocos de Swift Testing verificam o comportamento observado, inclusive quando ele é indesejado. Podem ser acrescentados ao fim de `Testes/MotorTestes/GravacaoTestes.swift` em uma cópia, para aproveitar os auxiliares privados. A reprodução de `tirar` usa o modelo do app. Nos casos com `Disco`, a operação injetada fixa uma ordem possível entre duas tarefas ou simula um erro específico. O ensaio de publicação do item 2 executa os dois conversores em paralelo com o `moveItem` real. A Lixeira desse ensaio é um diretório descartável.

## 1. Quem fica com foto.jpg

**Não confere com Lixeira.** No lote, faça também o JPEG precisar de conversão, por exemplo com um limite de tamanho menor que as duas imagens. Um JPEG que já está no prumo segue intacto nesse modo. Em `Gravacao.swift:137–149`, cada tarefa chama `disco.paraLixeira(origem)` e só depois `moverParaNomeLivre(...)`. Nenhuma reserva o nome que liberou.

| Ordem da publicação | Conteúdo de `foto.jpg` | Conteúdo de `foto 2.jpg` |
|---|---|---|
| PNG procura destino enquanto o JPEG original ainda existe, ou depois que a saída JPEG já voltou | Do JPEG | Do PNG |
| JPEG vai para a Lixeira, PNG publica, JPEG volta a procurar nome | Do PNG | Do JPEG |
| Ambas escolhem `foto.jpg` livre antes de mover | Pode ficar só a última publicação | Pode faltar. Ver item 2 |

Com **Sobrescrever**, o PNG muda de extensão e passa pela Lixeira. O JPEG passa por `disco.trocar(origem, temporario)` em `Gravacao.swift:123–127`. Com `foto.jpg` ocupado, o PNG recebe o sufixo. O JPEG não passa pelo algoritmo de sufixos, portanto a inversão em duas saídas da segunda linha não se repete por esse caminho. A publicação ainda depende da implementação da troca no volume (item 7). A ordem relevante é a das operações de disco, que pode diferir da ordem dos eventos `terminou`.

**Estrago.** Na inversão, só confunde nome e preserva as duas fotos. Na disputa simultânea, o teste parametrizado do item 2 confirmou dois sucessos para uma única saída em Lixeira.

<details>
<summary>Reprodução da inversão com imagens de orientações diferentes</summary>

```swift
@Test("O PNG ocupa o nome que o JPEG acabou de liberar")
func nomesEntreTarefas() throws {
    let b = try Bancada()
    let png = try b.imagem("foto.png", tipo: .png, largura: 300, altura: 600)
    let jpg = try b.imagem("foto.jpg", largura: 600, altura: 300)
    let fichaPNG = try Imagem.ficha(de: png)
    let (base, _) = try discoDeTeste(b)
    var discoJPEG = base
    discoJPEG.paraLixeira = { url in
        let guardado = try base.paraLixeira(url)
        let outra = try Gravacao.converter(png, ficha: fichaPNG, ajustes: pequeno,
            originais: .lixeira, pastaNova: nil, gravaveis: Imagem.gravaveis, disco: base)
        #expect(outra.saida == jpg)
        return guardado
    }
    let propria = try Gravacao.converter(jpg, ficha: Imagem.ficha(de: jpg), ajustes: pequeno,
        originais: .lixeira, pastaNova: nil, gravaveis: Imagem.gravaveis, disco: discoJPEG)
    #expect(propria.saida.lastPathComponent == "foto 2.jpg")
    #expect(try Imagem.ficha(de: jpg).altura == 200)
    #expect(try Imagem.ficha(de: propria.saida).largura == 200)
}
```

</details>

## 2. Um arquivo como destino de outro

**Não confere a garantia de preservar todo destino.** O trecho crítico é `let destino = ...livre(nome, existentes: existentes)` seguido de `try mover(arquivo, destino)` (`Gravacao.swift:185–198`). O laço só tenta de novo quando recebe `.fileWriteFileExists`. A Foundation documenta erro para um destino existente. No Mac testado, dois movimentos disparados juntos contra o mesmo nome inicialmente livre puderam concluir. Na primeira bateria de 50 pares por volume, os dois arquivos de origem desapareceram e ficou só um destino em 49 pares no APFS local, 48 no APFS sensível a caixa, 49 no FAT32 e 50 no exFAT. Esses números descrevem um ensaio sincronizado, sem estimar a frequência de uso normal. [Contrato de moveItem da Apple](https://developer.apple.com/documentation/foundation/filemanager/moveitem(at:to:))

Pelo conversor real, deixei ambas as tarefas escolherem o destino antes de liberar as chamadas de disco. As duas devolveram `Gravado` para o mesmo caminho. As fotos tinham orientações diferentes e só havia um JPEG na pasta. A conferência do passo 3 abre o temporário privado de cada tarefa. Ela ocorre antes da disputa pelo nome final.

**Onde o original está protegido.** Entre duas entradas distintas e estáveis, enquanto a entrada B existe na pasta, a listagem considera o seu nome ocupado. A troca do mesmo nome recebe a URL exata da própria origem B. Não encontrei um caminho que simplesmente escolha um vizinho existente e estável para substituí-lo. A janela perigosa abre quando o nome fica vago e outra tarefa passa a usá-lo. Com a mesma origem em duas filas, uma troca já autorizada pode então atingir a versão que a primeira fila acabou de publicar, ainda que outra leitura ou ação de Lixeira dependa desse caminho (item 3). Se a publicação de B falha depois de A ocupar seu nome, a tentativa de devolver B da Lixeira também encontra A. Reproduzi `.originalForaDoLugar`, com B na Lixeira e A legível no caminho antigo de B.

**Caixa e extensão.** `Saida.swift:14–19,23–32,47–48` preserva a grafia de uma extensão equivalente e procura nomes livres em minúsculas. Na imagem APFS sensível, substituí `Foto.JPG` com `foto.jpg` ao lado e conferi que os bytes deste último ficaram intactos. No APFS local sem distinção, as duas grafias da mesma entrada passaram uma só vez por `Entrada.expandir` no ensaio. `foto.jpeg` convertido para JPEG conserva `.jpeg`, enquanto `foto.png` pede `foto.jpg`. `.jpg` e `.jpeg` podem coexistir em ambos os volumes. A coincidência de formato não torna seus caminhos iguais.

**Estrago.** Perde uma saída já anunciada. Se a devolução encontra o nome reocupado, deixa o original na Lixeira.

<details>
<summary>Reprodução com duas conversões em paralelo e os movimentos reais</summary>

```swift
@Test("Duas conversões podem anunciar o mesmo arquivo como pronto", arguments: [Originais.pastaNova, .lixeira])
func publicacaoParalela(modo: Originais) async throws {
    let fm = FileManager.default
    for _ in 0..<50 {
        let b = try Bancada()
        let outraPasta = b.pasta.appendingPathComponent("B")
        try fm.createDirectory(at: outraPasta, withIntermediateDirectories: false)
        let a = try b.imagem(modo == .pastaNova ? "B/foto.jpg" : "foto.png",
            tipo: modo == .pastaNova ? .jpeg : .png, largura: 300, altura: 600)
        let c = try b.imagem("foto.jpg", largura: 600, altura: 300)
        let fa = try Imagem.ficha(de: a)
        let fc = try Imagem.ficha(de: c)
        let pasta = try modo == .pastaNova ? Gravacao.criarPastaNova(em: b.pasta, idioma: .portugues) : b.pasta
        let escolhidos = DispatchGroup()
        escolhidos.enter()
        escolhidos.enter()
        let (base, _) = try discoDeTeste(b)
        var disco = base
        let removidos = DispatchGroup()
        removidos.enter()
        removidos.enter()
        disco.paraLixeira = { origem in
            let url = try base.paraLixeira(origem)
            removidos.leave()
            guard removidos.wait(timeout: .now() + 5) == .success else { throw FalhaDeTeste() }
            return url
        }
        disco.mover = { de, para in
            if para.lastPathComponent == "foto.jpg" {
                escolhidos.leave()
                guard escolhidos.wait(timeout: .now() + 5) == .success else { throw FalhaDeTeste() }
            }
            try Disco.real.mover(de, para)
        }
        let sincronizado = disco
        @Sendable func publicar(_ url: URL, _ ficha: FichaDeImagem) async throws -> Gravado {
            try await withCheckedThrowingContinuation { resposta in
                DispatchQueue.global().async {
                    resposta.resume(with: Result {
                        try Gravacao.converter(url, ficha: ficha, ajustes: pequeno,
                            originais: modo, pastaNova: pasta, gravaveis: Imagem.gravaveis,
                            disco: sincronizado)
                    })
                }
            }
        }
        async let primeira = publicar(a, fa)
        async let segunda = publicar(c, fc)
        let (x, y) = try await (primeira, segunda)
        if x.saida == y.saida {
            let jpgs = try fm.contentsOfDirectory(atPath: pasta.path).filter { $0.hasSuffix(".jpg") }
            #expect(jpgs == ["foto.jpg"])
            #expect(try Imagem.ficha(de: x.saida).maiorLado == 200)
            return
        }
    }
    Issue.record("A corrida não apareceu nas 50 tentativas deste volume")
}
```

</details>


<details>
<summary>Reprodução da devolução que encontra outra foto no caminho</summary>

```swift
@Test("Outra saída ocupa a origem antes da devolução da Lixeira")
func devolucaoComConcorrente() throws {
    let b = try Bancada()
    let jpg = try b.imagem("foto.jpg")
    let png = try b.imagem("foto.png", tipo: .png)
    let ficha = try Imagem.ficha(de: png)
    let (base, lixeira) = try discoDeTeste(b)
    var disco = base
    disco.mover = { de, para in
        if de.lastPathComponent.hasPrefix(".prumo-") {
            _ = try Gravacao.converter(png, ficha: ficha, ajustes: pequeno, originais: .lixeira,
                pastaNova: nil, gravaveis: Imagem.gravaveis, disco: base)
            throw FalhaDeTeste()
        }
        try base.mover(de, para)
    }
    let guardado = lixeira.appendingPathComponent("foto.jpg")
    #expect(throws: ErroDoPrumo.originalForaDoLugar(guardado.path)) {
        try Gravacao.converter(jpg, ficha: Imagem.ficha(de: jpg), ajustes: pequeno,
            originais: .lixeira, pastaNova: nil, gravaveis: Imagem.gravaveis, disco: disco)
    }
    #expect(try Imagem.ficha(de: guardado).maiorLado == 400)
    #expect(try Imagem.ficha(de: jpg).maiorLado == 200)
}
```

</details>

## 3. A mesma origem em duas filas

**Não confere.** `Bancada.receber` cria um novo `Lote` a cada chamada. A deduplicação de `Entrada.swift:63–66` vale dentro de uma expansão. Cada `Fila.rodar` tem seu próprio grupo e limite. A ficha que atravessa a tela contém tamanho, sem identidade do momento da leitura. Em `Gravacao.swift:72,109–112`, a primeira barreira compara o tamanho com a ficha. A segunda compara identidade, tamanho e data antes de mexer no original. Entre essa comparação e `trocar` ou `paraLixeira` cabe uma conversão inteira. Uma entrada de mesmo tamanho substituída antes da primeira barreira pode inclusive virar a identidade de referência errada.

| Escolhas dos dois lotes | Resultado possível |
|---|---|
| Pasta nova + Pasta nova | Duas pastas e duas saídas para a mesma foto, sem aviso de duplicidade. Cada lote pode ser uma solicitação legítima. |
| Pasta nova + Lixeira | Se ambos lerem a foto original a tempo, ambos entregam. Se a leitura da Pasta nova vier depois, pode falhar no intervalo vazio ou ler a nova ocupante. Pasta nova não revalida a identidade após codificar. |
| Pasta nova + Sobrescrever | Pode entregar duas versões sem aviso. A primeira pode ter lido o conteúdo anterior à troca. Com mudança de nome aplicam-se também os estados da Lixeira. |
| Lixeira + Lixeira | Se ambas passaram pela última barreira, a segunda pode encontrar a origem ausente e falhar, ou mandar a saída recém-publicada pela primeira à Lixeira se ela reutilizou o caminho. Com mudança de extensão nas duas, o nome antigo normalmente continua ausente. |
| Lixeira + Sobrescrever | Com o mesmo nome, a ordem decide se a troca incide sobre uma saída anterior ou se a Lixeira guarda essa saída no lugar da versão esperada. Uma operação tardia também pode falhar. Sobrescrever com mudança de nome usa o ramo da Lixeira. |
| Sobrescrever + Sobrescrever | No mesmo nome, duas trocas podem terminar com sucesso. Só a última versão fica disponível no caminho que as duas entregas mostram. Se ambas mudam a extensão, vale a disputa da Lixeira. Se só uma muda, vale a combinação da linha anterior. |

`.originalMudou` barra várias ordens de execução, por exemplo quando a segunda tarefa volta a conferir e encontra o caminho vazio ou atributos diferentes. Uma falha de abertura também pode ocorrer antes. `copiarIntacto` dispensa essas duas verificações. Nos modos que mexem nos originais, sua ação simplesmente devolve sucesso com a URL de entrada (`Executor.swift:90–96`), que outro lote pode já ter movido.

Há um caso de original na Lixeira sem saída própria publicada se o movimento falhar e a devolução encontrar o caminho reocupado (item 2), ou se o app terminar nessa janela (item 4). Uma fila saudável concorrente, por si só, não implica perda de todos os bytes. Na reprodução abaixo, os dois lotes indicam sucesso e um resultado desaparece.

**Estrago.** Desde duas cópias sem aviso até perda de uma saída confirmada ou original fora do lugar.

<details>
<summary>Reprodução com duas trocas e dois tamanhos de saída</summary>

```swift
@Test("Duas filas podem confirmar resultados diferentes no mesmo caminho")
func duasTrocas() throws {
    let b = try Bancada()
    let url = try b.imagem("foto.jpg")
    let ficha = try Imagem.ficha(de: url)
    var segunda = Disco.real
    segunda.trocar = { original, novo in
        let primeira = try Gravacao.converter(original, ficha: ficha, ajustes: pequeno,
            originais: .sobrescrever, pastaNova: nil)
        #expect(try Imagem.ficha(de: primeira.saida).maiorLado == 200)
        return try Disco.real.trocar(original, novo)
    }
    let ultima = try Gravacao.converter(url, ficha: ficha, ajustes: memorias,
        originais: .sobrescrever, pastaNova: nil, gravaveis: Imagem.gravaveis, disco: segunda)
    #expect(ultima.saida.path == url.path)
    #expect(try Imagem.ficha(de: url).maiorLado == 400)
}
```

</details>

## 4. Encerramento durante o lote

**Não confere a proteção contra encerramento do processo.** O cancelamento cooperativo verifica `Task.isCancelled` antes de executar (`Executor.swift:56–63`). ⌘Q, queda do processo e desligamento podem impedir qualquer instrução posterior. O delegado também autoriza o encerramento ao fechar a última janela (`PrumoApp.swift:33–40`).

| Escolha | Estado observável se o processo parar |
|---|---|
| Pasta nova | Prontos pode ficar vazia ou parcial. Arquivos concluídos ficam visíveis. Um ativo pode deixar `.prumo-*` parcial ou conferido. A cópia intacta grava diretamente no nome público, sem temporário do Prumo. Os originais permanecem. |
| Lixeira | Até a conferência, pode sobrar o temporário com o original no lugar. Depois da remoção do nome e antes da publicação, o original pode estar só na Lixeira e a saída só no temporário. Depois da publicação, o disco pode estar correto mesmo sem o último evento na tela. |
| Sobrescrever | Com mudança de nome, vale a mesma janela da Lixeira. No mesmo nome, antes da chamada de troca há original e temporário. Depois do sucesso fica a saída. Durante uma interrupção dentro da Foundation, os estados recuperáveis dependem do volume, sem backup explícito do Prumo (item 7). |

A janela começa quando a Lixeira libera o nome e termina quando o movimento final o ocupa. Mesmo contando apenas do retorno de `paraLixeira` até o fim de `moverParaNomeLivre`, há listagem da pasta e potencialmente até 50 tentativas. O código não define um máximo de tempo. Um volume lento ou uma suspensão pode prolongar o intervalo indefinidamente. No teste abaixo, a imagem já abre como JPEG no temporário enquanto o nome público está ausente. Para falta de energia soma-se a durabilidade do sistema de arquivos. O motor não sincroniza explicitamente arquivo e diretório com a mídia.

Na abertura, `Bancada.lotes = []`. As preferências guardam receitas, sem registro de transações, URL da Lixeira ou caminho do temporário. A marca de Prontos só serve à expansão. Não encontrei varredura, retomada, alerta de lote parcial nem negociação de ⌘Q para aguardar a troca. Um erro de devolução sem URL de Lixeira pode ainda indicar o caminho de origem já vazio (`Gravacao.swift:154`, texto de `.originalForaDoLugar`).

**Estrago.** Deixa lixo escondido, entrega parcial e, no intervalo da Lixeira, original fora do lugar.

<details>
<summary>Fotografia do disco antes do movimento final</summary>

```swift
@Test("Depois da Lixeira, a saída só existe no temporário")
func entreOsDoisMovimentos() throws {
    let b = try Bancada()
    let url = try b.imagem("foto.png", tipo: .png)
    let ficha = try Imagem.ficha(de: url)
    let (base, lixeira) = try discoDeTeste(b)
    let pasta = b.pasta
    var disco = base
    disco.mover = { temporario, destino in
        #expect(!FileManager.default.fileExists(atPath: url.path))
        #expect(!FileManager.default.fileExists(atPath: destino.path))
        #expect(FileManager.default.fileExists(atPath: lixeira.appendingPathComponent("foto.png").path))
        #expect(temporarios(pasta) == [temporario.lastPathComponent])
        #expect(try Imagem.ficha(de: temporario).formato == .jpeg)
        try base.mover(temporario, destino)
    }
    _ = try Gravacao.converter(url, ficha: ficha, ajustes: pequeno, originais: .lixeira,
        pastaNova: nil, gravaveis: Imagem.gravaveis, disco: disco)
}
```

</details>

## 5. O arquivo 37 falha

**Confere para cada tarefa submetida. Não confere para todo arquivo recebido, nem para a limpeza incondicional.** Em `Executor.swift:54–70,83–97`, cada filho devolve um `Result` próprio. Uma falha não cancela o grupo. Após o fim de cada filho, a fila admite outro. No ensaio de 200 imagens, retirei a 37ª depois da leitura da ficha. Houve 200 IDs com exatamente um `terminou`, só o 37º falhou e 199 JPEGs chegaram a Prontos. O índice é de entrada, pois quatro tarefas podem terminar em outra ordem. Disco cheio ou volume desmontado pode fazer várias tarefas falharem pela mesma causa, inclusive tarefas em outros lotes que dependem do volume.

`ModeloDaBancada.swift:189–200,235–245,263–267` só monta tarefas para conversões e itens no prumo com ficha. Um formato já classificado como sem suporte aparece em “Fica para depois” no raio-x. Um arquivo ilegível pode ficar sem ficha. Nenhum dos dois ganha `terminou` ou linha de falha na entrega. Se não há nada para converter, a fila nem começa. Se a criação ou a marcação de Prontos falhar, o modelo guarda o erro antes da fila. Para falhas de execução, a entrega comum à Bancada e aos recortes mostra nome e motivo por arquivo (`Pronto.swift:40–49,66–78`, `JanelaDaBancada.swift:101–106,127–130`). Homônimos de pastas diferentes aparecem só com o nome-base, sem o caminho de origem.

**Escrita curta.** `Data.write(..., .withoutOverwriting)` protege a criação, sem compromisso de desfazer uma escrita parcial. Se lançar erro, o `catch` de `Gravacao.swift:91–103` tenta remover o pedaço antes de retornar `.naoGravou`. A conferência só começa se a escrita retornar com sucesso. Se voltar sem erro com dados truncados, `Imagem.swift:133–149` compara todos os bytes e exige imagem completa. Espaço esgotado, por si só, não implica falha ao remover. Se a pasta ficar inacessível, o `try?` esconde a falha de limpeza. O PR 8 já testa a escrita parcial e a truncada; o caso novo abaixo tira a pasta do caminho antes do descarte.

**Tirar durante a leitura.** `ModeloDaBancada.swift:410–418,439–443` retém o lote na tarefa de leitura. Se a pessoa usar “Tirar da bancada” em um lote automático antes da criação de `execucao`, `cancelar()` não tem fila para cancelar. Depois de removido, o lote ainda pode criar Prontos e converter em segundo plano. Confirmei uma saída no disco com a lista da Bancada vazia. Se a fila já começou, `tirar` cancela pendentes e remove a tela imediatamente, enquanto os ativos terminam. Os eventos do motor continuam, mas aquela entrega sai da interface.

**Estrago.** A falha individual fica isolada. A pessoa pode receber uma pasta de um lote retirado, deixar de ver uma falha ou encontrar temporário escondido após erro de limpeza.

<details>
<summary>Reprodução com 200 IDs</summary>

```swift
@Test("A tarefa 37 falha e a fila entrega os 200 IDs uma vez")
func falhaEntreDuzentas() async throws {
    let b = try Bancada()
    let modelo = try b.imagem("modelo.jpg")
    let pasta = try Gravacao.criarPastaNova(em: b.pasta, idioma: .portugues)
    var tarefas: [TarefaDoLote] = []
    for i in 1...200 {
        let url = b.pasta.appendingPathComponent("foto-\(i).jpg")
        try FileManager.default.copyItem(at: modelo, to: url)
        let ficha = try Imagem.ficha(de: url)
        tarefas.append(.init(id: UUID(), origem: url, ficha: ficha, acao: .converter(pequeno)))
        if i == 37 { try FileManager.default.removeItem(at: url) }
    }
    var fins: [UUID: Int] = [:]
    var falhas: Set<UUID> = []
    for await evento in Fila.rodar(tarefas, originais: .pastaNova, pastaNova: pasta).eventos {
        if case let .terminou(id, resultado) = evento {
            fins[id, default: 0] += 1
            if case .failure = resultado { falhas.insert(id) }
        }
    }
    #expect(fins == Dictionary(uniqueKeysWithValues: tarefas.map { ($0.id, 1) }))
    #expect(falhas == [tarefas[36].id])
    #expect(b.nomes(em: pasta).filter { $0.hasSuffix(".jpg") }.count == 199)
}
```

</details>


<details>
<summary>Reprodução da falha de limpeza após mudança de caminho</summary>

```swift
@Test("O pedaço sobrevive se a pasta deixa de responder pelo caminho da escrita")
func limpezaSemPasta() throws {
    let b = try Bancada()
    let url = try b.imagem("foto.jpg")
    let ficha = try Imagem.ficha(de: url)
    let pasta = try Gravacao.criarPastaNova(em: b.pasta, idioma: .portugues)
    let movida = b.pasta.appendingPathComponent("renomeada")
    var disco = Disco.real
    disco.escrever = { dados, temp in
        try dados.prefix(20).write(to: temp)
        try FileManager.default.moveItem(at: pasta, to: movida)
        throw CocoaError(.fileWriteOutOfSpace)
    }
    #expect(throws: ErroDoPrumo.naoGravou) {
        try Gravacao.converter(url, ficha: ficha, ajustes: pequeno, originais: .pastaNova,
            pastaNova: pasta, gravaveis: Imagem.gravaveis, disco: disco)
    }
    #expect(temporarios(movida).count == 1)
}
```

</details>


<details>
<summary>Reprodução com o modelo do app, em Testes/AppRevisao/Tirar.swift na cópia local</summary>

```swift
@MainActor @Test("Tirar antes da leitura permite uma entrega sem lote visível")
func tirarAntesDeLer() async throws {
    let raiz = URL(fileURLWithPath: #filePath).deletingLastPathComponent()
        .deletingLastPathComponent().deletingLastPathComponent()
    let modelo = raiz.appendingPathComponent("App/Recursos/Assets.xcassets/AppIcon.appiconset/icone-64.png")
    let fm = FileManager.default
    let pasta = fm.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
    try fm.createDirectory(at: pasta, withIntermediateDirectories: false)
    defer { try? fm.removeItem(at: pasta) }
    let foto = pasta.appendingPathComponent("foto.png")
    try fm.copyItem(at: modelo, to: foto)
    let bancada = Bancada()
    bancada.receber([foto], receita: CatalogoDeReceitas.memorias, rodar: true)
    let lote = try #require(bancada.lotes.first)
    bancada.tirar(lote)
    let limite = ContinuousClock.now + .seconds(10)
    while lote.etapa != .entrega && ContinuousClock.now < limite {
        try await Task.sleep(for: .milliseconds(10))
    }
    #expect(bancada.lotes.isEmpty)
    let saida = try #require(lote.prontos.first?.saida)
    #expect(fm.fileExists(atPath: saida.path))
}
```

</details>

Para este último teste, compilei `ModeloDaBancada.swift` e `IdiomaDoApp.swift` em um alvo de Swift Testing da cópia, com dependências `Motor` e `Regras` e imports `Foundation`, `Regras` e `Testing`. A chamada a `tirar` ocorre no ator principal antes de ceder a execução à leitura.

## 6. Homônimos de pastas diferentes

**Não confere a preservação das duas saídas. Confere a exclusão de Prontos na expansão normal.** `Entrada.swift:63–66` ordena por caminho completo. “Primeiro” em `let pastaDeOrigem = primeiro.deletingLastPathComponent()` é o primeiro dessa lista, inclusive se estiver em uma subpasta do diretório solto. `Lote.converter` cria uma pasta única ali (`ModeloDaBancada.swift:203–205,380–399`). A árvore de origem é achatada. Com publicação em sequência, A/foto.jpg e B/foto.jpg recebem nomes diferentes e a ordem decide o sufixo. Com publicações simultâneas, ambas podem devolver sucesso para o mesmo JPEG. O caso `.pastaNova` do teste do item 2 usa dois `foto.jpg`, um em cada diretório. O teste existente `colisao()` em `GravacaoTestes.swift:172–181` chama o primeiro conversor até o fim antes do segundo.

Prontos pode nascer dentro de uma pasta que acabou de ser solta. A expansão síncrona já terminou quando isso acontece. Na próxima expansão do pai, `if ehSaidaDoPrumo(item) { enumerador?.skipDescendants() }` exclui a descendência marcada. Soltar Prontos diretamente inclui suas imagens por desenho. Se o atributo desaparecer depois de uma marcação bem-sucedida e não houver arquivo de marca, uma expansão futura volta a incluí-las (item 7). Dois lotes também não compartilham um enumerador vivo.

**Estrago.** Pode perder uma saída e mostrar dois sucessos. As duas origens em Pasta nova ficam disponíveis para refazer a conversão.

## 7. FAT32, exFAT, SMB e iCloud Drive

**Não confere uma garantia uniforme de troca atômica ou recuperação.** O trecho de produção é `try FileManager.default.replaceItemAt(original, withItemAt: novo)` no mesmo volume. O contrato da Apple prevê preservação de dados e erros com o original deslocado. Ele não dá um compromisso universal de uma única operação atômica para todos os volumes, nem de persistência após queda de energia. O teste de capacidade `volumeSupportsSwapRenaming` só descreve o suporte à operação de troca de nomes do sistema. [Substituição de arquivo](https://developer.apple.com/documentation/foundation/filemanager/replaceitemat(_:withitemat:backupitemname:options:)) · [Capacidade de troca do volume](https://developer.apple.com/documentation/foundation/urlresourcekey/volumesupportsswaprenamingkey)

| Meio e evidência | Lixeira | Sobrescrever no mesmo nome | Marca de Prontos e identidade |
|---|---|---|---|
| FAT32, imagem montada com escrita | `trashItem` moveu para `.Trashes/<usuário>/` no próprio volume. | Substituição funcionou. O volume informou `swapRenaming == false`. | `setxattr` e leitura do atributo funcionaram por meio do macOS. Nenhum arquivo de marca foi necessário. Duas leituras do ID coincidiram antes da troca. A descrição do ID mudou depois dela. |
| exFAT, imagem montada com escrita | Mesmo resultado, com URL de retorno na Lixeira do volume. | Substituição funcionou. Também informou `false` para a troca de nomes. | O atributo pôde ser lido. ID presente e igual entre leituras sucessivas, diferente depois da substituição. |
| SMB, por contrato, sem servidor de ensaio | Depende da Lixeira acessível ao cliente, das permissões e da configuração do compartilhamento. Uma lixeira interna do servidor não fornece necessariamente uma URL de Lixeira ao cliente. | Depende do servidor e da montagem. Uma desconexão pode deixar o cliente sem confirmação do resultado. | Suporte a atributos e apresentação de IDs variam por servidor. Se gravar o atributo falhar, o Prumo tenta o arquivo oculto. Reconexão ou troca do objeto pode invalidar a identidade. |
| iCloud Drive com otimização, por contrato, sem conta de ensaio | A chamada atua na URL local fornecida pelo sistema. Disponibilidade, sincronização e propagação da remoção dependem do provedor. | Sucesso local não confirma a conclusão do envio à nuvem. Ausência do conteúdo, conflitos ou indisponibilidade podem fazer a leitura ou a troca falhar. | A marca vale enquanto estiver visível no diretório local. O app não verifica sua propagação a outro Mac. A identidade é a do objeto apresentado naquela leitura. O código não garante estabilidade após materialização ou conflito. |

Também amostrei `lstat` em paralelo a 100 substituições por volume e repeti a medição isolada cinco vezes. No FAT32 e no exFAT as consultas viram o caminho ocupado. Isso mede a presença do nome, sem provar que um leitor vê sempre os bytes antigos ou novos completos. No APFS sensível houve uma consulta com `ENOENT` numa rodada com a suíte completa. As cinco repetições isoladas não repetiram essa ausência. A garantia de recuperação do app não deve depender da duração dessa janela.

**Volume sem Lixeira.** Se o sistema recusar `trashItem`, o Prumo descarta o temporário e retorna `.lixeiraFalhou`, sem fallback para apagar o original. Quando a operação funciona, guarda em memória a URL que o sistema devolveu. A marcação só cria `.prumo-saida` se `setxattr` falhar. Quando ambas as tentativas falham, a criação de Prontos tenta remover a pasta e aborta. Um atributo aceito pode deixar de acompanhar a pasta em uma cópia ou sincronização posterior. [Lixeira da Foundation](https://developer.apple.com/documentation/foundation/filemanager/trashitem(at:resultingitemurl:)) · [Opções do Samba para clientes Mac](https://www.samba.org/samba/docs/current/man-html/vfs_fruit.8.html)

**Identidade e arquivo sob demanda.** `Gravacao.swift:232–246` pede ID, tamanho e data numa URL reconstruída. Se uma chave faltar, o conversor falha com `.originalMudou`, inclusive em Pasta nova. Uma mudança detectada na segunda leitura bloqueia os modos destrutivos. O contrato do identificador opaco prevê comparação por igualdade do objeto. O Prumo compara `String(describing: id)`. Nenhuma dessas verificações reserva o arquivo. No iCloud, `Imagem.ficha` e `codificar` abrem a URL com ImageIO. O provedor pode materializar os bytes, atrasar a abertura ou fazê-la falhar. O Prumo não pede download explicitamente, não espera pelo estado de disponibilidade e não usa `NSFileCoordinator`. Para virar foto, a entrada precisa fornecer propriedades de imagem e pixels decodificáveis. Um marcador sem imagem não vira JPEG. Se a ficha falhar, fica ilegível e sai da fila. [Identificador de recurso](https://developer.apple.com/documentation/foundation/urlresourcekey/fileresourceidentifierkey) · [Download de um item do iCloud](https://developer.apple.com/documentation/foundation/filemanager/startdownloadingubiquitousitem(at:))

**Original fora da Lixeira e sem sua saída no lugar.** Em `Gravacao.swift:128–134`, o tratamento de erro começa com `descartar()`. Depois, basta que *algo* exista no caminho da origem para retornar `.naoGravou` antes de examinar `NSFileOriginalItemLocationKey`. Simulei uma troca que desloca o original, encontra o caminho reocupado e informa a URL correta no erro. O original continua recuperável no outro endereço, mas o app omite esse endereço. Se o provedor informar a própria URL de trabalho como local de recuperação, o descarte pode apagar o original antes de tentar devolvê-lo. O segundo teste demonstra a ordem destrutiva com um erro injetado. Nenhum dos volumes ensaiados apresentou espontaneamente esse erro. Não encontrei exclusão permanente do original por `trashItem` nas operações reais realizadas.

**Estrago.** Pode deixar o original deslocado sem indicar onde está. No erro simulado em que o temporário contém o único original, perde os dados.

<details>
<summary>Reprodução da localização de recuperação omitida após reocupação</summary>

```swift
@Test("Uma saída concorrente esconde o endereço de recuperação")
func erroComCaminhoReocupado() throws {
    let b = try Bancada()
    let url = try b.imagem("foto.jpg")
    let fora = b.pasta.appendingPathComponent("deslocado.jpg")
    let antes = try conteudo(url)
    let ficha = try Imagem.ficha(de: url)
    var disco = Disco.real
    disco.trocar = { origem, _ in
        try FileManager.default.moveItem(at: origem, to: fora)
        try Data("ocupante".utf8).write(to: origem, options: .withoutOverwriting)
        throw NSError(domain: NSCocoaErrorDomain, code: CocoaError.fileWriteUnknown.rawValue,
                      userInfo: ["NSFileOriginalItemLocationKey": fora])
    }
    #expect(throws: ErroDoPrumo.naoGravou) {
        try Gravacao.converter(url, ficha: ficha, ajustes: pequeno, originais: .sobrescrever,
            pastaNova: nil, gravaveis: Imagem.gravaveis, disco: disco)
    }
    #expect(try conteudo(fora) == antes)
    #expect(try conteudo(url) == Data("ocupante".utf8))
}
```

</details>


<details>
<summary>Reprodução condicional do descarte do arquivo a recuperar</summary>

```swift
@Test("O descarte precede a recuperação informada pelo sistema")
func recuperacaoNoTemporario() throws {
    let b = try Bancada()
    let url = try b.imagem("foto.jpg")
    let ficha = try Imagem.ficha(de: url)
    let pasta = b.pasta
    var disco = Disco.real
    disco.trocar = { original, temp in
        // Simula um provedor que deslocou o original para a URL de trabalho.
        try FileManager.default.removeItem(at: temp)
        try FileManager.default.moveItem(at: original, to: temp)
        throw NSError(domain: NSCocoaErrorDomain, code: CocoaError.fileWriteUnknown.rawValue,
                      userInfo: ["NSFileOriginalItemLocationKey": temp])
    }
    do {
        _ = try Gravacao.converter(url, ficha: ficha, ajustes: pequeno, originais: .sobrescrever,
            pastaNova: nil, gravaveis: Imagem.gravaveis, disco: disco)
        Issue.record("A troca deveria falhar")
    } catch {
        guard case .originalForaDoLugar(let caminho) = error else { throw error }
        #expect(!FileManager.default.fileExists(atPath: caminho))
    }
    #expect(!FileManager.default.fileExists(atPath: url.path))
    #expect(temporarios(pasta).isEmpty)
}
```

</details>

## 8. Links simbólicos e apelidos do Finder

**Não confere tratar toda entrada como uma foto independente.** `Entrada.swift:41–60` aceita diretamente o item que não identifica como diretório comum. Dentro da pasta exige `.isRegularFile == true`. Em `Entrada.swift:65`, `resolvingSymlinksInPath()` serve apenas de chave de deduplicação. A lista devolve a primeira URL recebida para aquela chave. Se a entrada contiver link e alvo, até a ordem da seleção pode escolher sobre qual caminho se trabalha.

| Entrada recebida pelo Prumo | Resultado observado no APFS local |
|---|---|
| Link simbólico para foto, solto diretamente com extensão de imagem | Entra com a URL do link. ImageIO leu os pixels do alvo fora da pasta. A ficha usou o tamanho do próprio link. Lixeira moveu o link e publicou uma foto regular ao lado. O alvo manteve os bytes. Sobrescrever no mesmo nome retornou `.naoGravou` neste Mac e preservou o link e o alvo. Com extensão diferente, usa o ramo da Lixeira. |
| Mesmo link, dentro de pasta solta | Ficou de fora pela propriedade de arquivo regular. Um link simbólico de diretório dentro da árvore também não é uma subárvore a percorrer. Solto diretamente no ensaio, entrou como item isolado, sem expandir os filhos. |
| Apelido do Finder, solto ou dentro da pasta | Criei um arquivo de apelido válido com bookmark e extensão `.jpg`. Entrou nos dois casos como arquivo regular. ImageIO não abriu o apelido e não houve troca. Sem extensão reconhecida, fica fora da conversão pela classificação. |
| URL entregue já resolvida pelo painel ou Finder, ou URL com diretório intermediário simbólico | O motor recebe o caminho efetivo apresentado pelo chamador. Se ele já aponta para o alvo, os passos destrutivos podem atingir o arquivo real fora da pasta visual. O aplicativo não impõe um limite de diretório nem verifica cada ancestral. O ensaio do apelido acima começa na URL do apelido. |

**Outro caminho de Pasta nova.** Para um link direto classificado no prumo num lote misto, `copiarIntacto` usa `copyItem`. Um link relativo copiado para Prontos continuou apontando para o mesmo texto relativo, que ali não tinha alvo. A operação teve sucesso e entregou um link quebrado. Com um link absoluto, a entrega pode continuar dependendo do original externo. Se o alvo mudar sem o link mudar, a identidade colhida do link também não protege os pixels lidos.

**Estrago.** A Lixeira pode guardar só o link, e Prontos pode anunciar uma foto que não abre. O alvo externo permaneceu intacto no ensaio do link direto.

<details>
<summary>Reprodução da Lixeira de um link direto</summary>

```swift
@Test("O link solto permite ler a foto de fora e mandar o link para a Lixeira")
func linkSolto() throws {
    let b = try Bancada()
    let fm = FileManager.default
    let pasta = b.pasta.appendingPathComponent("entrada", isDirectory: true)
    try fm.createDirectory(at: pasta, withIntermediateDirectories: false)
    let alvo = try b.imagem("fora.jpg")
    let antes = try conteudo(alvo)
    let link = pasta.appendingPathComponent("atalho.jpg")
    try fm.createSymbolicLink(at: link, withDestinationURL: alvo)
    #expect(Entrada.expandir([pasta]).isEmpty)
    #expect(Entrada.expandir([link]) == [link])
    let gravado = try Gravacao.converter(link, ficha: Imagem.ficha(de: link), ajustes: pequeno,
        originais: .lixeira, pastaNova: nil)
    guard case .naLixeira(let destino) = gravado.original else {
        Issue.record("Faltou o destino na Lixeira")
        return
    }
    b.limparDepois(destino)
    let movido = try #require(destino)
    #expect(try fm.destinationOfSymbolicLink(atPath: movido.path) == alvo.path)
    #expect(try conteudo(alvo) == antes)
    #expect(try Imagem.ficha(de: gravado.saida).maiorLado == 200)
}
```

</details>


<details>
<summary>Reprodução da saída quebrada em Prontos</summary>

```swift
@Test("A cópia do link relativo fica quebrada em Prontos")
func copiaDoLink() throws {
    let b = try Bancada()
    let fm = FileManager.default
    let alvo = try b.imagem("alvo.jpg")
    let link = b.pasta.appendingPathComponent("atalho.jpg")
    try fm.createSymbolicLink(atPath: link.path, withDestinationPath: alvo.lastPathComponent)
    let pasta = try Gravacao.criarPastaNova(em: b.pasta, idioma: .portugues)
    let copia = try Gravacao.copiarIntacto(link, para: pasta)
    #expect(try fm.destinationOfSymbolicLink(atPath: copia.path) == "alvo.jpg")
    #expect(!fm.fileExists(atPath: copia.path))
}
```

</details>

## 9. Escolha dos originais nos ambientes

**Confere para as filas iniciadas pelas telas.** O seletor do recorte grava `$lote.originais` (`PainelDoRecorte.swift:21–34`). O botão do recorte chama `lote.converter()` (`CentrosDosAmbientes.swift:246–257`). O painel só está disponível em `.raioX`. No ator principal, o lote monta as tarefas e chama `Fila.rodar(tarefas, originais: originais, pastaNova: pastaNova)` antes de ceder a execução. A função recebe o enum por valor. Todos os filhos, inclusive os ainda pendentes, usam essa mesma escolha.

O drop na janela pequena usa `rodar: true, mostrar: false` e o drop na favorita usa `rodar: true` (`JanelaPequena.swift:29–33`, `Trilho.swift:116`). Ambos passam por `receber`, que instancia um lote com `var originais: Originais = .pastaNova`. Preferências e receitas não transportam o destino destrutivo de um lote anterior. Um **clique** na favorita só marca a receita e pode aplicá-la ao lote em raio-x, preservando a escolha desse lote. Essa ação não dispara a fila (`ModeloDaBancada.swift:349–354`).

**Estrago.** Nenhuma troca de destino em andamento identificada.

## 10. Remover metadados nos caminhos dos ambientes

**Confere a passagem dos ajustes. Não confere a garantia de saída sem GPS.** No catálogo, @bsurda pede `.remover`, Memórias e HEIC para JPEG começam com `.manter`. `Lote.init` e `usar` copiam os ajustes da receita. ⌘1 chama `ir(para:)`, que muda seleção e ambiente visível. O lote retém seus ajustes, inclusive o lado máximo alterado na Bancada e oculto em Converter (`Ambiente.swift`, `ModeloDaBancada.swift:52–76,328–335`). Uma alteração manual de “Remover” para “Manter” prevalece explicitamente sobre o catálogo. A seleção de outra receita substitui o conjunto de ajustes. Nenhuma dessas mudanças afeta uma tarefa já criada.

Na conversão, o trajeto é `.converter(ajustes)` → `Gravacao.converter` → `Imagem.codificar`. Só `if ajustes.metadados == .manter` importa os dicionários da origem (`Imagem.swift:82–101`). Com @bsurda sem mudança manual e GPS detectado, o raio-x manda converter ou indica formato sem suporte. Não encontrei conversão silenciosa de “Remover” para “Manter” por troca de ambiente.

O desvio fica **antes** do codificador. Em `RaioX.swift:74–79`, `guard ficha.formato == .heic else { return .noPrumo }` vem antes da regra de GPS da linha 89. No recorte Converter, use “HEIC para JPEG”, marque **Remover** e solte um HEIC que será convertido junto de um JPEG com GPS. O JPEG vai para `.copiarIntacto`. A foto copiada contém as coordenadas. O mesmo retorno antecipado ocorre para destino HEIC quando `soHEIC` está ativo. Um lote avulso pode encobrir o defeito por forçar conversão. Se nenhuma imagem precisa converter num lote múltiplo, a tela nem inicia a fila.

Há outra corrida sem `soHEIC`. A decisão de copiar usa a ficha lida anteriormente. Se o caminho receber uma nova versão com GPS entre o raio-x e a cópia, `Executor.swift:90–96` copia os bytes atuais sem reler a ficha, conferir identidade ou aplicar os ajustes. Reproduzi substituindo um PNG mínimo sem GPS por bytes de um JPEG com GPS, no mesmo caminho, depois da classificação. O arquivo em Prontos abriu com GPS. O teste do PR 8 com GPS em XMP verifica o veredito para a ficha certa. Ele não passa por nenhuma dessas duas rotas de cópia.

**Estrago.** Expõe localização na saída entregue com “Remover”, inclusive quando o usuário não vê erro algum.

<details>
<summary>Reprodução com Remover na receita do recorte</summary>

```swift
@Test("Remover no recorte HEIC ainda copia o GPS do JPEG")
func gpsNaCopia() throws {
    let b = try Bancada()
    let url = try b.imagem("convidado.jpg")
    let ficha = try Imagem.ficha(de: url)
    var ajustes = CatalogoDeReceitas.heicParaJPEG.ajustes
    ajustes.metadados = .remover
    #expect(ficha.temGPS)
    #expect(RaioX.avaliar(ficha, ajustes) == .noPrumo)
    let pasta = try Gravacao.criarPastaNova(em: b.pasta, idioma: .portugues)
    let tarefa = TarefaDoLote(id: UUID(), origem: url, ficha: ficha, acao: .copiarIntacto)
    let saida = try Fila.executar(tarefa, originais: .pastaNova, pastaNova: pasta).get().saida
    #expect(try Imagem.ficha(de: saida).temGPS)
}
```

</details>


<details>
<summary>Reprodução com troca de versão depois da classificação</summary>

```swift
@Test("Outra versão entre a leitura e a cópia leva GPS para Prontos")
func fichaVencidaNaCopia() throws {
    let b = try Bancada()
    let modelo = try b.imagem("com-gps.jpg")
    let url = b.pasta.appendingPathComponent("foto.png")
    let ajustes = AjustesDeImagem(formato: .png, qualidade: 80, ladoMaximo: nil, metadados: .remover)
    let limpos = try #require(Data(base64Encoded:
        "iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAIAAACQd1PeAAAADElEQVR4nGP4z8AAAAMBAQDJ/pLvAAAAAElFTkSuQmCC"))
    try limpos.write(to: url)
    let ficha = try Imagem.ficha(de: url)
    try #require(RaioX.avaliar(ficha, ajustes) == .noPrumo)
    let tarefa = TarefaDoLote(id: UUID(), origem: url, ficha: ficha, acao: .copiarIntacto)
    try conteudo(modelo).write(to: url, options: .atomic)
    let pasta = try Gravacao.criarPastaNova(em: b.pasta, idioma: .portugues)
    let saida = try Fila.executar(tarefa, originais: .pastaNova, pastaNova: pasta).get().saida
    #expect(try Imagem.ficha(de: saida).temGPS)
}
```

</details>

## Decisão para a 0.3

| Quando | Correção e critério de aceite |
|---|---|
| **Ação imediata** | Impedir publicação concorrente sobre a mesma entrada de diretório, inclusive conversão e cópia intacta. Sob disputa, cada sucesso precisa corresponder a uma saída distinta, com os pixels da entrada correta. Reservar nomes considerando as origens do lote elimina também a inversão do item 1. |
| **Ação imediata** | Coordenar o uso da mesma origem entre lotes até a publicação ou devolução. Vincular a ficha à versão lida. Uma tarefa tardia deve reconhecer uma versão substituída e preservar a entrega que a outra já confirmou. |
| **Ação imediata** | Fazer “Remover” valer também para a decisão de cópia. Cobrir lote misto com GPS e mudança de versão depois do raio-x. A aceitação deve inspecionar o arquivo efetivamente entregue. |
| **Antes do vídeo** | Tornar recuperável a janela da Lixeira. No encerramento normal, aguardar as trocas ativas. Para queda, registrar informação suficiente para reconciliar temporário, destino e original na próxima abertura. Em erro de substituição, localizar o original antes do descarte e conferir quem ocupa o caminho. Validar com desconexão de SMB e arquivo do iCloud ainda não materializado antes de estender a garantia a esses meios. |
| **Antes do vídeo** | Impedir que um lote retirado ainda durante a leitura inicie a fila. Definir o tratamento de links diretos para que uma cópia pronta seja uma imagem utilizável e a escolha destrutiva identifique a entrada efetivamente afetada. |
| **Pode esperar** | Tornar determinística a preferência de sufixo entre duas origens de pastas diferentes depois de garantidos os dois conteúdos. Mostrar a pasta ao lado de falhas homônimas e distinguir os itens deixados no raio-x dos erros de execução na entrega. Duas solicitações explícitas de Pasta nova podem continuar gerando duas pastas. |


## Verificação da correção

As filas reservam os caminhos de origem e de saída. O JPEG que volta da Lixeira conserva o próprio nome, inclusive se o PNG publicar durante a troca. Em Prontos, a ordem de publicação ainda decide qual dos homônimos de pastas diferentes recebe o sufixo. A cópia intacta passa por um temporário e o motor confere a ficha antes de anunciar a entrega.

O motor grava o caminho e o SHA-256 da saída conferida antes de chamar a Lixeira. A reabertura conclui a publicação quando consegue identificar os arquivos. Se outro arquivo ocupou o destino, o app indica onde encontrar os envolvidos e conserva o registro para outra tentativa. O encerramento normal aguarda os itens ativos, inclusive os de uma fila retirada da bancada.

| Ensaio no Mac | Resultado após a correção |
|---|---|
| Pacote Swift e build Debug | 77 testes passaram. O Xcode compilou o app e conferiu os recursos nos dois idiomas. |
| Concorrência | Quatro testes de colisão e reserva passaram em 20 rodadas consecutivas. A conferência abriu as saídas e comparou as dimensões ou os bytes com a origem correspondente. |
| Volumes | Oito testes passaram em cada imagem montada de APFS sensível a caixa, FAT32 e exFAT. No exFAT, a publicação usou criação exclusiva e conferência da cópia porque o volume recusou a renomeação exclusiva. |
| Processo interrompido | Com uma Lixeira descartável, encerrei o processo antes da remoção, dentro da chamada após mover o original, antes de publicar e logo depois da publicação. Outro processo reconciliou o registro em cada caso. Com um ocupante no destino, indicou a pendência e preservou os bytes do ocupante. |
| Retirada durante a leitura | O ensaio com o modelo do app retirou um lote automático antes da leitura. A pasta de entrada continuou só com o original. |
| Falha individual e GPS | Das 200 tarefas, apenas a 37ª falhou após a retirada de sua origem. O lote misto com Remover entregou JPEG sem GPS e a troca por uma foto com GPS depois do raio-x impediu a cópia. |

Continuam sem ensaio físico a desconexão de SMB, a materialização de um arquivo do iCloud e a perda de energia. A recuperação cobre a troca registrada. Os itens da fila que ainda aguardavam execução precisam ser submetidos de novo.
