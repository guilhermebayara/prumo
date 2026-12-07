// swift-tools-version: 6.2
// Os módulos do Prumo, no molde do Review. O app, gerado pelo XcodeGen a partir do project.yml,
// depende deste pacote. Os testes dos módulos rodam pelo pacote, sem compilar o app:
//   swift test --scratch-path build/pacote
import PackageDescription

let package = Package(
    name: "PrumoModulos",
    platforms: [.macOS("27.0")],
    products: [
        .library(name: "Regras", targets: ["Regras"]),
        .library(name: "Motor", targets: ["Motor"]),
    ],
    targets: [
        // Funções puras: receitas, raio-x, nomes de saída, textos nos dois idiomas.
        .target(name: "Regras", path: "Fontes/Regras"),
        // O que mexe em arquivo: leitura e gravação de imagem pelo ImageIO, e o cuidado com os
        // originais (pasta nova, Lixeira, sobrescrever).
        .target(name: "Motor", dependencies: ["Regras"], path: "Fontes/Motor"),

        .testTarget(name: "RegrasTestes", dependencies: ["Regras"], path: "Testes/RegrasTestes"),
        .testTarget(name: "MotorTestes", dependencies: ["Motor", "Regras"], path: "Testes/MotorTestes"),
    ]
)
