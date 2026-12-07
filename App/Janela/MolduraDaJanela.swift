import AppKit
import SwiftUI

/// Os três botões da janela centrados na linha do topo de 52 pt, sobre a barra lateral, como na
/// Bancada (copiado do Review, base comum). O SwiftUI não posiciona esses botões, então a moldura faz pelo AppKit, no mesmo
/// caminho do BFO (MolduraDaJanela de lá): repõe só quando o AppKit avisa que mexeu neles.
struct MolduraDaJanela: NSViewRepresentable {
    func makeNSView(context: Context) -> VistaDaMoldura { VistaDaMoldura() }
    func updateNSView(_ vista: VistaDaMoldura, context: Context) {}
}

final class VistaDaMoldura: NSView {
    /// Centro do botão de fechar, a partir da borda esquerda da janela.
    static let centroDoPrimeiro: CGFloat = 22
    /// Passo entre os botões, o do macOS medido no BFO.
    static let passo: CGFloat = 23

    private var observadores: [NSObjectProtocol] = []
    /// Enquanto repõe, os avisos que a própria reposição causa não voltam a ela.
    private var repondo = false
    private var marcada = false

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        observadores.forEach(NotificationCenter.default.removeObserver)
        observadores = []
        guard let janela = window else { return }

        let central = NotificationCenter.default
        func observar(_ aviso: Notification.Name, _ objeto: AnyObject) {
            observadores.append(central.addObserver(forName: aviso, object: objeto, queue: .main) { [weak self] _ in
                MainActor.assumeIsolated {
                    self?.reporBotoes()
                    self?.reporDepois()
                }
            })
        }
        for aviso in [NSWindow.didResizeNotification, NSWindow.didExitFullScreenNotification,
                      NSWindow.didBecomeKeyNotification, NSWindow.didResignKeyNotification] {
            observar(aviso, janela)
        }
        for tipo in [NSWindow.ButtonType.closeButton, .miniaturizeButton, .zoomButton] {
            guard let botao = janela.standardWindowButton(tipo) else { continue }
            botao.postsFrameChangedNotifications = true
            observar(NSView.frameDidChangeNotification, botao)
        }
        reporBotoes()
        reporDepois()
    }

    /// Mais uma vez depois da arrumação em curso do AppKit.
    private func reporDepois() {
        guard !marcada else { return }
        marcada = true
        Task { @MainActor [weak self] in
            self?.marcada = false
            self?.reporBotoes()
        }
    }

    private func reporBotoes() {
        guard !repondo, let janela = window, !janela.styleMask.contains(.fullScreen),
              let fechar = janela.standardWindowButton(.closeButton),
              let minimizar = janela.standardWindowButton(.miniaturizeButton),
              let zoom = janela.standardWindowButton(.zoomButton),
              let faixa = fechar.superview?.superview
        else { return }
        repondo = true
        defer { repondo = false }

        let altura = Medidas.linhaDoTopo
        var quadro = faixa.frame
        quadro.size.height = altura
        quadro.origin.y = janela.frame.height - altura
        faixa.frame = quadro

        for (indice, botao) in [fechar, minimizar, zoom].enumerated() {
            botao.setFrameOrigin(NSPoint(
                x: Self.centroDoPrimeiro - botao.frame.width / 2 + Self.passo * CGFloat(indice),
                y: (altura - botao.frame.height) / 2
            ))
        }
    }
}
