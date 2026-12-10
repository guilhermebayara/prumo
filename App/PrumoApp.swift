import AppKit
import Motor
import Regras
import SwiftUI

/// O Prumo é uma janela só, a Bancada. Arquivos chegam soltos na janela, no ícone do Dock, pelo
/// Abrir com do Finder ou pelo ⌘O.
@main
struct PrumoApp: App {
    @NSApplicationDelegateAdaptor(DelegadoDoApp.self) private var delegado

    var body: some Scene {
        Window(Text(verbatim: "Prumo"), id: "bancada") {
            JanelaDaBancada(bancada: .compartilhada)
        }
        // A casca é do app, como no Review: sem barra de título desenhada, com os três botões da
        // janela sobre a linha do topo (MolduraDaJanela).
        .windowStyle(.hiddenTitleBar)
        .defaultSize(width: 1280, height: 820)
        .windowResizability(.contentMinSize)
        .commands { ComandosDoPrumo() }

        // A janela pequena de cada ambiente (⌥⌘ e o número), sempre na frente.
        WindowGroup(id: "pequena", for: Ambiente.self) { $ambiente in
            JanelaPequena(ambiente: ambiente ?? .comprimir, bancada: .compartilhada)
        }
        .windowResizability(.contentSize)
        .windowLevel(.floating)
        .restorationBehavior(.disabled)
    }
}

/// Recebe o que a pessoa solta no ícone do Dock ou abre com o Prumo pelo Finder.
@MainActor
final class DelegadoDoApp: NSObject, NSApplicationDelegate {
    func applicationWillFinishLaunching(_ notification: Notification) {
        let avisos = Recuperacao.reconciliar(.doApp)
        guard !avisos.isEmpty else { return }
        let alerta = NSAlert()
        alerta.messageText = Idioma.doApp.texto("Lote interrompido", "Interrupted batch")
        alerta.informativeText = avisos.joined(separator: "\n\n")
        alerta.runModal()
    }

    func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
        Bancada.compartilhada.prepararEncerramento()
        guard Lote.filasAtivas.wait(timeout: .now()) != .success else { return .terminateNow }
        Lote.filasAtivas.notify(queue: .main) { sender.reply(toApplicationShouldTerminate: true) }
        return .terminateLater
    }

    func application(_ application: NSApplication, open urls: [URL]) {
        Bancada.compartilhada.receber(urls)
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { true }

    /// Menu do Dock: as janelas pequenas e as favoritas.
    func applicationDockMenu(_ sender: NSApplication) -> NSMenu? {
        let menu = NSMenu()
        for ambiente in Ambiente.noTrilho where ambiente.recorte {
            let item = NSMenuItem(title: TextosDosAmbientes.janelaPequena(ambiente, .doApp),
                                  action: #selector(abrirJanelaPequena(_:)), keyEquivalent: "")
            item.target = self
            item.representedObject = ambiente.rawValue
            menu.addItem(item)
        }
        let favoritas = Bancada.compartilhada.favoritas
        if !favoritas.isEmpty {
            menu.addItem(.separator())
            for receita in favoritas {
                let item = NSMenuItem(title: receita.nome(.doApp), action: #selector(abrirFavorita(_:)), keyEquivalent: "")
                item.target = self
                item.representedObject = receita.id
                menu.addItem(item)
            }
        }
        return menu
    }

    @objc private func abrirJanelaPequena(_ item: NSMenuItem) {
        guard let valor = item.representedObject as? String, let ambiente = Ambiente(rawValue: valor) else { return }
        Bancada.compartilhada.abrirJanelaPequena?(ambiente)
    }

    @objc private func abrirFavorita(_ item: NSMenuItem) {
        guard let id = item.representedObject as? String, let receita = CatalogoDeReceitas.receita(id: id) else { return }
        Bancada.compartilhada.abrirJanelaPrincipal?()
        Bancada.compartilhada.abrir(favorita: receita)
    }
}
