import Regras
import SwiftUI

/// Menus do Prumo: Arquivo ganha Abrir (⌘O) e o menu Lote leva Converter (⌘↩), Mostrar no Finder
/// e Tirar da bancada. Os textos estão no catálogo (Recursos/Localizable.xcstrings).
struct ComandosDoPrumo: Commands {
    @FocusedValue(Bancada.self) private var bancada
    @Environment(\.openWindow) private var abrirJanela

    var body: some Commands {
        // Visualizar: ⌘1 a ⌘3 trocam o ambiente, as favoritas logo abaixo e ⌥⌘ com o número abre
        // o ambiente em janela pequena (docs/briefs/ambientes.md).
        CommandGroup(before: .sidebar) {
            Section(TextosDosAmbientes.ambiente(.doApp)) {
                ForEach(Ambiente.noTrilho, id: \.self) { ambiente in
                    Button(ambiente.nome(.doApp)) {
                        abrirJanela(id: "bancada")
                        Bancada.compartilhada.ir(para: ambiente)
                    }
                    .keyboardShortcut(KeyEquivalent(Character("\(ambiente.numero)")), modifiers: .command)
                }
            }
            if !Bancada.compartilhada.favoritas.isEmpty {
                Section(TextosDosAmbientes.favoritas(.doApp)) {
                    ForEach(Bancada.compartilhada.favoritas) { receita in
                        Button(receita.nome(.doApp)) {
                            abrirJanela(id: "bancada")
                            Bancada.compartilhada.abrir(favorita: receita)
                        }
                    }
                }
            }
            Section {
                ForEach(Ambiente.noTrilho.filter(\.recorte), id: \.self) { ambiente in
                    Button(TextosDosAmbientes.janelaPequena(ambiente, .doApp)) {
                        abrirJanela(id: "pequena", value: ambiente)
                    }
                    .keyboardShortcut(KeyEquivalent(Character("\(ambiente.numero)")), modifiers: [.option, .command])
                }
            }
            Divider()
        }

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
