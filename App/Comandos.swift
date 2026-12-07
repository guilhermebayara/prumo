import Regras
import SwiftUI

/// Menus do Prumo: Arquivo ganha Abrir (⌘O) e o menu Lote leva Converter (⌘↩), Mostrar no Finder
/// e Tirar da bancada. Os textos estão no catálogo (Recursos/Localizable.xcstrings).
struct ComandosDoPrumo: Commands {
    @FocusedValue(Bancada.self) private var bancada

    var body: some Commands {
        CommandGroup(replacing: .newItem) {
            Button("Abrir…") { Bancada.compartilhada.abrir() }
                .keyboardShortcut("o")
        }

        CommandMenu("Lote") {
            Button("Converter") { bancada?.lote?.converter() }
                .keyboardShortcut(.return, modifiers: .command)
                .disabled(bancada?.lote?.podeConverter != true)

            Button("Parar a fila") { bancada?.lote?.cancelar() }
                .keyboardShortcut(".", modifiers: .command)
                .disabled(bancada?.lote?.etapa != .fila)

            Divider()

            Button("Mostrar no Finder") { bancada?.lote?.mostrarNoFinder() }
                .keyboardShortcut("r", modifiers: [.option, .command])
                .disabled(bancada?.lote?.etapa != .entrega)

            Button("Tirar da bancada") {
                if let bancada, let lote = bancada.lote { bancada.tirar(lote) }
            }
            .keyboardShortcut(.delete, modifiers: .command)
            .disabled(bancada?.lote == nil)
        }
    }
}
