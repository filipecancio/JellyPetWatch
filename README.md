# JellyPetWatch (watchOS — SwiftUI + SDF Liquid Glass Tamagotchi) 🫧⌚️💖

Um Tamagotchi minimalista e tátil para **Apple Watch (watchOS 10+)** construído com **SwiftUI**, usando a mesma tecnologia matemática de **Signed Distance Fields (SDF) + Smooth Minimum (`smin`) + Óptica Liquid Glass** do projeto `membrana-ios`.

---

## ✨ Como Funciona a Tecnologia Jelly (Paridade com `membrana-ios`)

* **📐 Signed Distance Fields + Smooth Minimum (`smin`)**:
  * O corpo do bichinho (`sdRoundBox`), suas orelhinhas gelatinosas (`sdCircle`), a gota de *Snack* e a esfera invisível do seu dedo ao fazer carinho são fundidos em tempo real usando o *Polynomial Smooth Minimum Quadrático* de Inigo Quilez (`smin(a, b, k)`), retornando tanto a distância escalar combinada quanto o fator de interpolação de cor (`blend`).
* **💧 Óptica Liquid Glass a 60 FPS no Apple Watch (`JellyPetSDFShader.swift`)**:
  * **Normal Map Analítico ($\nabla d$)**: Calcula o gradiente 2D do campo de distância por diferenças finitas para reconstruir a curvatura 3D da gota gelatinosa.
  * **Refração com Dispersão Cromática (R/G/B)**: Desvia a malha óptica e os orbes luminosos do fundo na borda curva do bichinho, com iluminação especular *Blinn-Phong* e *rim light* Fresnel cristalino.
  * **Rosto Kawaii Embutido na Gelatina**: Olhinhos que piscam naturalmente e viram arquinhos felizes (`^ ^`) durante o carinho, bochechas rosadas e boquinha que acompanham o vetor de deformação elástica.
* **🎢 Física de Mola 360° + Haptics de Pulso**:
  * Arraste ou toque em qualquer direção para puxar, amassar e acariciar a gelatina; ao soltar, um oscilador harmônico subamortecido faz o bichinho balançar (efeito *jiggle*) acompanhado do Taptic Engine (`WKInterfaceDevice.current().play(.click)`).
  * **Digital Crown**: Gire a coroa do Apple Watch para calibrar a tensão elástica da membrana (`Blend K` de `14 pt` a `52 pt`).

---

## 🗂️ Estrutura do Projeto

```text
JellyPetWatch/
├── JellyPetWatch.xcodeproj/               # Projeto Xcode (Target watchOS: JellyPetWatch)
└── JellyPetWatch/
    ├── JellyPetWatchApp.swift             # Entry point (@main)
    ├── Models/
    │   └── JellyPetState.swift            # Estado do Tamagotchi (afeto, humor, essências Liquid Glass, partículas)
    ├── Views/
    │   └── JellyPetWatchScreen.swift      # Mostrador principal, HUD compacto e Digital Crown
    ├── Components/
    │   └── JellyPetMembraneView.swift     # Cena 60 FPS, física de mola 360° e gestos de carinho
    ├── Shaders/
    │   ├── JellyPetSDFShader.swift        # Fragment Shader GPU (SDF + smin + Refração Liquid Glass + Rosto Kawaii)
    │   └── JellyPetMembrane.metal         # Referência Metal [[ stitchable ]]
    └── Assets.xcassets/                   # Ícone e cores do app
```

---

## 🚀 Como Executar no Xcode

1. Abra o projeto no Xcode:
   ```bash
   open /Users/cancio/.gemini/antigravity/scratch/JellyPetWatch/JellyPetWatch.xcodeproj
   ```
2. Selecione um simulador de **Apple Watch** (ex: *Apple Watch Series 12 (46mm)* ou *Apple Watch Ultra*) e pressione **Run (`⌘R`)**.

