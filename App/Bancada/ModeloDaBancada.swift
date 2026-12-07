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
    var estado: Estado = .lendo

    var nome: String { url.lastPathComponent }
}

/// Um lote: os arquivos que chegaram juntos, a receita, os ajustes e o que fazer com os originais.
/// Um arquivo só é o caso avulso, que abre direto nos ajustes com antes e depois.
@Observable @MainActor
final class Lote: Identifiable {
    let id = UUID()
    /// Pasta onde nasce a pasta nova ("Prontos"), ao lado do lote.
    let pastaDeOrigem: URL
    let nome: String
    var arquivos: [ArquivoNaBancada]
    private(set) var receita: Receita?
    /// Ajustes do lote. Começam iguais aos da receita; o que mudar à mão vale só para este lote.
    var ajustes: AjustesDeImagem
    var originais: Originais = .pastaNova
    var etapa: Etapa = .chegada
    private(set) var pastaNova: URL?
    var sugestaoAberta = false
    var erro: ErroDoPrumo?
    @ObservationIgnored private var fila: Task<Void, Never>?
    /// Os arquivos que a fila converteu (os outros foram copiados ou ficaram como estavam).
    private(set) var convertidos: Set<ArquivoNaBancada.ID> = []
    let gravaveis = Imagem.gravaveis

    init(pastaDeOrigem: URL, nome: String, arquivos: [ArquivoNaBancada], receita: Receita?) {
        self.pastaDeOrigem = pastaDeOrigem
        self.nome = nome
        self.arquivos = arquivos
        self.receita = receita
        ajustes = receita?.ajustes ?? .semReceita
    }

    var avulso: Bool { arquivos.count == 1 }

    func usar(_ receita: Receita?) {
        self.receita = receita
        ajustes = receita?.ajustes ?? .semReceita
        sugestaoAberta = false
    }

    /// Campos mexidos à mão em relação à receita.
    var ajustadosAMao: Set<CampoDosAjustes> {
        CampoDosAjustes.diferentes(ajustes, receita?.ajustes ?? .semReceita)
    }

    // MARK: Raio-x

    func veredito(_ arquivo: ArquivoNaBancada) -> Veredito {
        guard arquivo.tipo == .imagem else { return RaioX.avaliar(tipo: arquivo.tipo) }
        guard let ficha = arquivo.ficha else { return arquivo.estado == .lendo ? .noPrumo : .ilegivel }
        return RaioX.avaliar(ficha, ajustes, gravaveis: gravaveis)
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
            return gravaveis.contains(ajustes.formatoDeSaida(para: ficha.formato))
        }
    }

    var lidos: Int { arquivos.filter { $0.estado != .lendo }.count }
    var fotos: Int { arquivos.filter { $0.tipo == .imagem }.count }
    var heic: Int { arquivos.filter { $0.ficha?.formato == .heic }.count }

    // MARK: Leitura

    func ler() async {
        for arquivo in arquivos where arquivo.tipo == .imagem {
            let url = arquivo.url
            let ficha = await Task.detached(priority: .userInitiated) { try? Imagem.ficha(de: url) }.value
            atualizar(arquivo.id) {
                $0.ficha = ficha
                $0.estado = .lido
            }
        }
        for indice in arquivos.indices where arquivos[indice].estado == .lendo {
            arquivos[indice].estado = .lido
        }
        etapa = .raioX
    }

    // MARK: Fila

    var podeConverter: Bool { etapa == .raioX && !paraConverter.isEmpty }

    func converter() {
        guard podeConverter else { return }
        let converter = Set(paraConverter.map(\.id))
        convertidos = converter
        var tarefas: [TarefaDoLote] = []
        for arquivo in arquivos {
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

        let eventos = Fila.rodar(tarefas, originais: originais, pastaNova: pastaNova)
        fila = Task { [weak self] in
            for await evento in eventos {
                self?.aplicar(evento)
            }
            self?.etapa = .entrega
        }
    }

    /// Para a fila: os arquivos que ainda não começaram saem dela sem mudança.
    func cancelar() {
        fila?.cancel()
    }

    private func aplicar(_ evento: EventoDaFila) {
        switch evento {
        case .comecou(let id):
            atualizar(id) { $0.estado = .trabalhando }
        case .terminou(let id, let resultado):
            atualizar(id) { arquivo in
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

enum Preferencias {
    static let ultimaReceita = "ultimaReceita"
}

/// A bancada: os lotes abertos e o selecionado.
@Observable @MainActor
final class Bancada {
    static let compartilhada = Bancada()

    var lotes: [Lote] = []
    var selecionado: Lote.ID?

    var lote: Lote? { lotes.first { $0.id == selecionado } }

    var ultimaReceita: Receita? {
        CatalogoDeReceitas.receita(id: UserDefaults.standard.string(forKey: Preferencias.ultimaReceita))
    }

    /// Recebe arquivos e pastas soltos na janela, no Dock ou abertos pelo ⌘O.
    func receber(_ urls: [URL], receita: Receita? = nil) {
        let arquivos = Self.expandir(urls)
        guard let primeiro = arquivos.first else { return }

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
            receita: receita
        )
        lotes.append(lote)
        selecionado = lote.id
        let pedirReceita = receita == nil && !lote.avulso
        Task {
            await lote.ler()
            if pedirReceita { lote.sugestaoAberta = true }
        }
    }

    func tirar(_ lote: Lote) {
        lote.cancelar()
        lotes.removeAll { $0.id == lote.id }
        if selecionado == lote.id { selecionado = lotes.last?.id }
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
        var resultado: [URL] = []
        let fm = FileManager.default
        for url in urls {
            guard !TipoDeArquivo.ehOcultoDoMac(url.lastPathComponent) else { continue }
            let valores = try? url.resourceValues(forKeys: [.isDirectoryKey, .isPackageKey])
            if valores?.isDirectory == true, valores?.isPackage != true {
                let enumerador = fm.enumerator(at: url, includingPropertiesForKeys: [.isRegularFileKey],
                                               options: [.skipsHiddenFiles, .skipsPackageDescendants])
                while let item = enumerador?.nextObject() as? URL {
                    if (try? item.resourceValues(forKeys: [.isRegularFileKey]).isRegularFile) == true,
                       !TipoDeArquivo.ehOcultoDoMac(item.lastPathComponent),
                       item.pathComponents.allSatisfy({ !$0.hasPrefix(".prumo-") }) {
                        resultado.append(item)
                    }
                }
            } else {
                resultado.append(url)
            }
        }
        return resultado.sorted { $0.path.localizedStandardCompare($1.path) == .orderedAscending }
    }
}
