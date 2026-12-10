import AppKit
import Foundation
import Motor
import Observation
import Regras

/// Um arquivo na bancada.
struct ArquivoNaBancada: Identifiable, Hashable {
    enum Estado: Hashable {
        case lendo
        case lido
        case naFila
        case trabalhando
        case pronto(Gravado)
        case falhou(ErroDoPrumo)
    }

    let id = UUID()
    let url: URL
    let tipo: TipoDeArquivo
    var ficha: FichaDeImagem?
    var video: FichaDeVideo?
    var estado: Estado = .lendo
    /// Quanto do vídeo já foi, enquanto ele roda.
    var progresso: Double?

    var nome: String { url.lastPathComponent }
    /// Peso do original, lido na ficha.
    var bytes: Int64? { ficha?.bytes ?? video?.bytes }
}

/// Um lote: os arquivos que chegaram juntos, a receita, os ajustes e o que fazer com os originais.
/// Um arquivo só é o caso avulso, que abre direto nos ajustes com antes e depois.
@Observable @MainActor
final class Lote: Identifiable {
    static let filasAtivas = DispatchGroup()
    private var retirado = false
    let id = UUID()
    /// Pasta onde nasce a pasta nova ("Prontos"), ao lado do lote.
    let pastaDeOrigem: URL
    let nome: String
    /// O ambiente onde o lote nasceu. A Bancada vê todos; cada recorte vê os seus.
    let ambiente: Ambiente
    var arquivos: [ArquivoNaBancada]
    private(set) var receita: Receita?
    /// Ajustes do lote. Começam iguais aos da receita; o que mudar à mão vale só para este lote.
    var ajustes: AjustesDeImagem
    /// Perfil de tela do lote, quando a receita é de vídeo.
    var ajustesDeVideo: AjustesDeVideo?
    var originais: Originais = .pastaNova
    var etapa: Etapa = .chegada
    private(set) var pastaNova: URL?
    var sugestaoAberta = false
    var erro: ErroDoPrumo?
    @ObservationIgnored private var fila: Task<Void, Never>?
    @ObservationIgnored private var execucao: ExecucaoDaFila?
    /// Os arquivos que a fila converteu (os outros foram copiados ou ficaram como estavam).
    private(set) var convertidos: Set<ArquivoNaBancada.ID> = []
    let gravaveis = Imagem.gravaveis

    init(pastaDeOrigem: URL, nome: String, arquivos: [ArquivoNaBancada], receita: Receita?, ambiente: Ambiente = .bancada) {
        self.pastaDeOrigem = pastaDeOrigem
        self.nome = nome
        self.ambiente = ambiente
        self.arquivos = arquivos
        self.receita = receita
        ajustes = receita?.ajustes ?? .semReceita
        ajustesDeVideo = receita?.video
    }

    /// Uma imagem só: abre direto nos ajustes, com antes e depois. Vídeo sozinho segue pelo raio-x.
    var avulso: Bool { arquivos.count == 1 && arquivos[0].tipo == .imagem }

    func usar(_ receita: Receita?) {
        self.receita = receita
        ajustes = receita?.ajustes ?? .semReceita
        ajustesDeVideo = receita?.video
        sugestaoAberta = false
    }

    /// Campos mexidos à mão em relação à receita.
    var ajustadosAMao: Set<CampoDosAjustes> {
        CampoDosAjustes.diferentes(ajustes, receita?.ajustes ?? .semReceita)
            .union(CampoDosAjustes.diferentes(video: ajustesDeVideo, receita?.video))
    }

    /// Ajustes mexidos que o recorte do ambiente do lote esconde.
    var ajustesForaDoRecorte: Set<CampoDosAjustes> {
        ambiente.foraDoRecorte(ajustadosAMao)
    }

    // MARK: Estimativa

    /// Peso estimado de cada arquivo que vai mudar, medido codificando em memória.
    private(set) var estimativas: [ArquivoNaBancada.ID: Int64] = [:]
    /// A estimativa terminou para os ajustes atuais.
    private(set) var estimativaPronta = false

    /// Codifica em memória cada arquivo que vai mudar, até 30. Acima disso, os outros usam a razão
    /// medida nos do mesmo formato. A estimativa é refeita quando os ajustes mudam.
    func estimar() async {
        estimativaPronta = false
        let todos = paraConverter.compactMap { arquivo -> Amostra? in
            guard let ficha = arquivo.ficha else { return nil }
            return Amostra(id: arquivo.id, url: arquivo.url, ficha: ficha)
        }
        let medidos = Array(todos.prefix(30))
        let ajustes = self.ajustes
        let gravaveis = self.gravaveis
        let resultado = await Task.detached(priority: .utility) { () -> [UUID: Int64]? in
            var bytes: [UUID: Int64] = [:]
            for item in medidos {
                if Task.isCancelled { return nil }
                guard let dados = try? Imagem.codificar(item.url, ficha: item.ficha, ajustes: ajustes, gravaveis: gravaveis)
                else { continue }
                bytes[item.id] = Int64(dados.count)
            }
            return bytes
        }.value
        guard !Task.isCancelled, var bytes = resultado else { return }

        // Razão por formato de origem, para os que passaram de 30.
        var antesPor: [FormatoDeImagem: Int64] = [:]
        var depoisPor: [FormatoDeImagem: Int64] = [:]
        for item in medidos {
            guard let depois = bytes[item.id] else { continue }
            antesPor[item.ficha.formato, default: 0] += item.ficha.bytes
            depoisPor[item.ficha.formato, default: 0] += depois
        }
        for item in todos.dropFirst(30) {
            guard let antes = antesPor[item.ficha.formato], antes > 0, let depois = depoisPor[item.ficha.formato] else { continue }
            bytes[item.id] = Int64(Double(item.ficha.bytes) * Double(depois) / Double(antes))
        }
        estimativas = bytes
        estimativaPronta = true
    }

    /// Peso estimado da saída de um arquivo que vai mudar.
    func estimado(_ arquivo: ArquivoNaBancada) -> Int64? {
        estimativas[arquivo.id]
    }

    // MARK: Raio-x

    func veredito(_ arquivo: ArquivoNaBancada) -> Veredito {
        switch arquivo.tipo {
        case .imagem:
            if ajustesDeVideo != nil { return .outroTipo(.imagem) }
            guard let ficha = arquivo.ficha else { return arquivo.estado == .lendo ? .noPrumo : .ilegivel }
            return RaioX.avaliar(ficha, ajustes, gravaveis: gravaveis)
        case .video where Ferramentas.temVideo:
            guard let ajustesDeVideo else { return .outroTipo(.video) }
            guard let video = arquivo.video else { return arquivo.estado == .lendo ? .noPrumo : .ilegivel }
            return RaioX.avaliar(video, ajustesDeVideo, extensao: arquivo.url.pathExtension)
        default:
            return RaioX.avaliar(tipo: arquivo.tipo)
        }
    }

    struct GrupoNaTela: Identifiable {
        let grupo: GrupoDoRaioX
        let arquivos: [ArquivoNaBancada]
        var id: GrupoDoRaioX { grupo }
    }

    /// Os grupos do raio-x, na ordem da tela, só os que têm arquivo.
    var grupos: [GrupoNaTela] {
        let porGrupo = Dictionary(grouping: arquivos) { veredito($0).grupo }
        return GrupoDoRaioX.allCases.compactMap { grupo in
            guard let lista = porGrupo[grupo], !lista.isEmpty else { return nil }
            return GrupoNaTela(grupo: grupo, arquivos: lista)
        }
    }

    /// Arquivos que a fila vai converter. No avulso, o arquivo converte mesmo no prumo: quem abriu
    /// um arquivo só quer a saída dele com os ajustes da tela.
    var paraConverter: [ArquivoNaBancada] {
        arquivos.filter { arquivo in
            let v = veredito(arquivo)
            if v.grupo.converte { return true }
            guard avulso, v == .noPrumo, let ficha = arquivo.ficha else { return false }
            return ajustesDeVideo == nil && gravaveis.contains(ajustes.formatoDeSaida(para: ficha.formato))
        }
    }

    var lidos: Int { arquivos.filter { $0.estado != .lendo }.count }
    var fotos: Int { arquivos.filter { $0.tipo == .imagem }.count }
    var videos: Int { arquivos.filter { $0.tipo == .video }.count }
    var heic: Int { arquivos.filter { $0.ficha?.formato == .heic }.count }

    // MARK: Leitura

    func ler() async {
        for arquivo in arquivos where arquivo.tipo == .imagem {
            guard !retirado else { return }
            let url = arquivo.url
            let ficha = await Task.detached(priority: .userInitiated) { try? Imagem.ficha(de: url) }.value
            guard !retirado else { return }
            atualizar(arquivo.id) {
                $0.ficha = ficha
                $0.estado = .lido
            }
        }
        if Ferramentas.temVideo {
            for arquivo in arquivos where arquivo.tipo == .video {
                guard !retirado else { return }
                let url = arquivo.url
                let ficha = await Task.detached(priority: .userInitiated) { try? Video.ficha(de: url) }.value
                guard !retirado else { return }
                atualizar(arquivo.id) {
                    $0.video = ficha
                    $0.estado = .lido
                }
            }
        }
        for indice in arquivos.indices where arquivos[indice].estado == .lendo {
            arquivos[indice].estado = .lido
        }
        etapa = .raioX
    }

    // MARK: Fila

    var podeConverter: Bool { !retirado && etapa == .raioX && !paraConverter.isEmpty }

    func converter() {
        guard podeConverter else { return }
        let converter = Set(paraConverter.map(\.id))
        convertidos = converter
        var tarefas: [TarefaDoLote] = []
        for arquivo in arquivos {
            if let video = arquivo.video {
                if converter.contains(arquivo.id), let ajustesDeVideo {
                    tarefas.append(TarefaDoLote(id: arquivo.id, origem: arquivo.url, video: video,
                                                acao: .converterVideo(ajustesDeVideo)))
                } else if veredito(arquivo) == .noPrumo {
                    tarefas.append(TarefaDoLote(id: arquivo.id, origem: arquivo.url, video: video, acao: .copiarIntacto))
                }
                continue
            }
            guard let ficha = arquivo.ficha else { continue }
            if converter.contains(arquivo.id) {
                tarefas.append(TarefaDoLote(id: arquivo.id, origem: arquivo.url, ficha: ficha, acao: .converter(ajustes)))
            } else if veredito(arquivo) == .noPrumo {
                tarefas.append(TarefaDoLote(id: arquivo.id, origem: arquivo.url, ficha: ficha, acao: .copiarIntacto))
            }
        }

        if originais == .pastaNova {
            do {
                pastaNova = try Gravacao.criarPastaNova(em: pastaDeOrigem, idioma: .doApp)
            } catch {
                self.erro = (error as Error as? ErroDoPrumo) ?? .naoGravou
                return
            }
        }
        let ids = Set(tarefas.map(\.id))
        for indice in arquivos.indices where ids.contains(arquivos[indice].id) {
            arquivos[indice].estado = .naFila
        }
        etapa = .fila
        erro = nil
        if let receita { UserDefaults.standard.set(receita.id, forKey: Preferencias.ultimaReceita) }

        Self.filasAtivas.enter()
        let execucao = Fila.rodar(tarefas, originais: originais, pastaNova: pastaNova)
        self.execucao = execucao
        fila = Task { [weak self] in
            defer { Lote.filasAtivas.leave() }
            for await evento in execucao.eventos {
                self?.aplicar(evento)
            }
            self?.largarPastaVazia()
            self?.etapa = .entrega
        }
    }

    /// Parar antes do primeiro pronto deixaria a pasta nova vazia ao lado do lote. rmdir só tira
    /// pasta vazia, então nada que tenha chegado lá é apagado.
    private func largarPastaVazia() {
        guard prontos.isEmpty, let pasta = pastaNova else { return }
        if rmdir(pasta.path) == 0 { pastaNova = nil }
    }

    /// Para a fila: os arquivos que ainda não começaram saem dela sem mudança. Os que estão em
    /// andamento terminam, e a tela continua recebendo o resultado deles.
    func cancelar() {
        execucao?.cancelar()
    }

    func retirar() {
        retirado = true
        cancelar()
    }

    private func aplicar(_ evento: EventoDaFila) {
        switch evento {
        case .comecou(let id):
            atualizar(id) { $0.estado = .trabalhando }
        case .progresso(let id, let fracao):
            atualizar(id) { $0.progresso = fracao }
        case .terminou(let id, let resultado):
            atualizar(id) { arquivo in
                arquivo.progresso = nil
                switch resultado {
                case .success(let gravado): arquivo.estado = .pronto(gravado)
                case .failure(let erro): arquivo.estado = .falhou(erro)
                }
            }
        }
    }

    private func atualizar(_ id: ArquivoNaBancada.ID, _ mudar: (inout ArquivoNaBancada) -> Void) {
        guard let indice = arquivos.firstIndex(where: { $0.id == id }) else { return }
        mudar(&arquivos[indice])
    }

    // MARK: Entrega

    var prontos: [Gravado] {
        arquivos.compactMap { arquivo -> Gravado? in
            if case .pronto(let gravado) = arquivo.estado { return gravado }
            return nil
        }
    }

    var falhas: [ArquivoNaBancada] {
        arquivos.filter { arquivo in
            if case .falhou = arquivo.estado { return true }
            return false
        }
    }

    /// Saídas para mostrar no Finder: a pasta nova, ou as saídas ao lado dos originais.
    func mostrarNoFinder() {
        if let pastaNova {
            NSWorkspace.shared.activateFileViewerSelecting([pastaNova])
        } else {
            NSWorkspace.shared.activateFileViewerSelecting(prontos.map(\.saida))
        }
    }
}

private struct Amostra: Sendable {
    let id: UUID
    let url: URL
    let ficha: FichaDeImagem
}

enum Preferencias {
    static let ultimaReceita = "ultimaReceita"
    static let favoritas = "receitasFavoritas"
}

/// A bancada: os lotes abertos, o ambiente à vista e o lote selecionado.
@Observable @MainActor
final class Bancada {
    static let compartilhada = Bancada()
    private var encerrando = false

    func prepararEncerramento() {
        encerrando = true
        for lote in lotes { lote.retirar() }
    }

    var lotes: [Lote] = []
    private(set) var selecionado: Lote.ID?
    /// O ambiente à vista na janela principal.
    private(set) var ambiente: Ambiente = .bancada
    /// O último lote escolhido em cada ambiente, para voltar a ele.
    private var selecionadoPor: [Ambiente: Lote.ID] = [:]
    /// A receita marcada em cada ambiente, por uma favorita. Sem marca, vale a padrão do ambiente.
    private var marcada: [Ambiente: Receita] = [:]
    private(set) var favoritas: [Receita] = Bancada.lerFavoritas()
    /// Abre uma janela pequena; quem sabe abrir janelas (a janela principal) preenche ao aparecer.
    @ObservationIgnored var abrirJanelaPequena: ((Ambiente) -> Void)?
    /// Traz a janela principal para a frente.
    @ObservationIgnored var abrirJanelaPrincipal: (() -> Void)?

    /// Os lotes à vista: todos na Bancada, os do ambiente num recorte.
    var lotesVisiveis: [Lote] {
        ambiente == .bancada ? lotes : lotes.filter { $0.ambiente == ambiente }
    }

    var lote: Lote? { lotesVisiveis.first { $0.id == selecionado } }

    var ultimaReceita: Receita? {
        CatalogoDeReceitas.receita(id: UserDefaults.standard.string(forKey: Preferencias.ultimaReceita))
    }

    func selecionar(_ lote: Lote) {
        selecionado = lote.id
        selecionadoPor[ambiente] = lote.id
    }

    /// ⌘1 a ⌘3. Na Bancada o lote escolhido continua escolhido; num recorte, volta ao último
    /// lote daquele ambiente.
    func ir(para destino: Ambiente) {
        guard destino.funciona else { return }
        if destino != .bancada, lote?.ambiente != destino {
            let lembrado = selecionadoPor[destino].flatMap { id in lotes.first { $0.id == id && $0.ambiente == destino } }
            selecionado = (lembrado ?? lotes.last { $0.ambiente == destino })?.id
        }
        ambiente = destino
        if let selecionado { selecionadoPor[destino] = selecionado }
    }

    // MARK: Receitas

    func receita(de ambiente: Ambiente) -> Receita? {
        marcada[ambiente] ?? ambiente.receitaPadrao
    }

    /// Marca a receita que vale nos lotes novos do ambiente (janela pequena e favorita).
    func marcar(_ receita: Receita, em ambiente: Ambiente) {
        marcada[ambiente] = receita
    }

    /// Um clique na favorita: abre o ambiente dela com ela marcada.
    func abrir(favorita receita: Receita) {
        ir(para: receita.ambiente)
        marcada[receita.ambiente] = receita
        if let lote, lote.ambiente == receita.ambiente, lote.etapa == .raioX { lote.usar(receita) }
    }

    func ehFavorita(_ receita: Receita) -> Bool { favoritas.contains { $0.id == receita.id } }

    func alternarFavorita(_ receita: Receita) {
        if ehFavorita(receita) {
            favoritas.removeAll { $0.id == receita.id }
        } else {
            favoritas.append(receita)
        }
        UserDefaults.standard.set(favoritas.map(\.id), forKey: Preferencias.favoritas)
    }

    private static func lerFavoritas() -> [Receita] {
        let ids = UserDefaults.standard.stringArray(forKey: Preferencias.favoritas) ?? CatalogoDeReceitas.favoritasPadrao
        return ids.compactMap { CatalogoDeReceitas.receita(id: $0) }
    }

    // MARK: Chegada

    /// Recebe arquivos e pastas. Sem ambiente, o lote nasce onde a pessoa está. Num recorte, vem
    /// com a receita do ambiente. `rodar` põe na fila assim que a leitura termina (favorita e janela
    /// pequena); um lote novo sempre começa com os originais intactos, em pasta nova.
    /// `mostrar` leva a janela principal até o lote; a janela pequena não mexe nela.
    func receber(_ urls: [URL], receita: Receita? = nil, ambiente destino: Ambiente? = nil,
                 rodar: Bool = false, mostrar: Bool = true) {
        guard !encerrando else { return }
        let arquivos = Self.expandir(urls)
        guard let primeiro = arquivos.first else { return }
        let ambienteDoLote = destino ?? ambiente
        var receitaDoLote = receita ?? (ambienteDoLote.recorte ? self.receita(de: ambienteDoLote) : nil)
        // Só vídeo num ambiente cuja receita marcada é de imagem: vem com o perfil de tela padrão.
        let soVideo = arquivos.allSatisfy { TipoDeArquivo.de(extensao: $0.pathExtension) == .video }
        if receita == nil, soVideo, receitaDoLote?.video == nil, let deVideo = ambienteDoLote.receitaPadraoDeVideo {
            receitaDoLote = deVideo
        }

        let pastaDeOrigem = primeiro.deletingLastPathComponent()
        let nome: String
        if arquivos.count == 1 {
            nome = primeiro.lastPathComponent
        } else if urls.count == 1, (try? urls[0].resourceValues(forKeys: [.isDirectoryKey]).isDirectory) == true {
            nome = urls[0].lastPathComponent
        } else {
            nome = Textos.nomeDoLote(pasta: pastaDeOrigem.lastPathComponent,
                                     hora: Date.now.formatted(date: .omitted, time: .shortened), .doApp)
        }

        let lote = Lote(
            pastaDeOrigem: pastaDeOrigem,
            nome: nome,
            arquivos: arquivos.map { ArquivoNaBancada(url: $0, tipo: TipoDeArquivo.de(extensao: $0.pathExtension)) },
            receita: receitaDoLote,
            ambiente: ambienteDoLote
        )
        lotes.append(lote)
        if mostrar {
            if ambiente != ambienteDoLote { ambiente = ambienteDoLote }
            selecionar(lote)
        } else {
            selecionadoPor[ambienteDoLote] = lote.id
        }
        let pedirReceita = receitaDoLote == nil && !lote.avulso
        Task {
            await lote.ler()
            guard lotes.contains(where: { $0.id == lote.id }), !encerrando else { return }
            if rodar {
                lote.converter()
            } else if pedirReceita {
                lote.sugestaoAberta = true
            }
        }
    }

    /// Os últimos arquivos prontos de um ambiente, do mais novo para o mais velho.
    func ultimosProntos(em ambiente: Ambiente, quantos: Int = 3) -> [(nome: String, antes: Int64, depois: Int64)] {
        var resultado: [(nome: String, antes: Int64, depois: Int64)] = []
        for lote in lotes.reversed() where lote.ambiente == ambiente {
            for arquivo in lote.arquivos.reversed() where lote.convertidos.contains(arquivo.id) {
                guard case .pronto(let gravado) = arquivo.estado else { continue }
                resultado.append((arquivo.nome, arquivo.bytes ?? 0, gravado.bytes))
                if resultado.count == quantos { return resultado }
            }
        }
        return resultado
    }

    /// O lote mais novo de um ambiente, para o Abrir pasta da janela pequena.
    func ultimoLote(em ambiente: Ambiente) -> Lote? {
        lotes.last { $0.ambiente == ambiente }
    }

    func tirar(_ lote: Lote) {
        lote.retirar()
        lotes.removeAll { $0.id == lote.id }
        if selecionado == lote.id { selecionado = lotesVisiveis.last?.id }
    }

    /// ⌘O: o Finder abre para escolher arquivos ou pastas.
    func abrir(receita: Receita? = nil) {
        let painel = NSOpenPanel()
        painel.allowsMultipleSelection = true
        painel.canChooseDirectories = true
        painel.canChooseFiles = true
        painel.prompt = String(localized: "Pôr na bancada")
        guard painel.runModal() == .OK else { return }
        receber(painel.urls, receita: receita)
    }

    /// Arquivos de verdade dentro das pastas, sem os ocultos do Mac, em ordem de nome como o Finder.
    nonisolated static func expandir(_ urls: [URL]) -> [URL] {
        Entrada.expandir(urls)
    }
}
