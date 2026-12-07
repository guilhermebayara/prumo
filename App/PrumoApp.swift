import AppKit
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
    }
}

/// Recebe o que a pessoa solta no ícone do Dock ou abre com o Prumo pelo Finder.
@MainActor
final class DelegadoDoApp: NSObject, NSApplicationDelegate {
    func application(_ application: NSApplication, open urls: [URL]) {
        Bancada.compartilhada.receber(urls)
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { true }
}
