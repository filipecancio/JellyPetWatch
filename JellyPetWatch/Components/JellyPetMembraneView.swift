import SwiftUI
import SpriteKit
import WatchKit
import simd

/// Cena 100% em Swift usando nós nativos do SpriteKit (`SKShapeNode`, `SKNode`),
/// sem `SKShader` e sem código GLSL/Metal em string.
/// Reconstrói o bichinho gelatinoso (orelhinhas, corpo com fusão orgânica, gota de snack,
/// brilho Liquid Glass e rosto Kawaii) diretamente com geometria `CGPath` e `SKShapeNode` a 60 FPS.
final class JellyPetShaderScene: SKScene {
    // MARK: - Camadas de Fundo (Orbes e Grade Óptica)
    private let bgGridNode = SKShapeNode()
    private let bgOrb1Node = SKShapeNode(circleOfRadius: 48)
    private let bgOrb2Node = SKShapeNode(circleOfRadius: 44)

    // MARK: - Nós do Corpo Gelatinoso (SKShapeNode)
    private let outerGlowNode = SKShapeNode()
    private let leftEarNode = SKShapeNode(circleOfRadius: 11)
    private let rightEarNode = SKShapeNode(circleOfRadius: 11)
    private let membraneBridgeNode = SKShapeNode()
    private let touchBlobNode = SKShapeNode(circleOfRadius: 23)
    private let snackDropNode = SKShapeNode(circleOfRadius: 14)
    private let mainBodyNode = SKShapeNode()
    private let specularHighlightNode = SKShapeNode()
    private let innerRimNode = SKShapeNode()

    // MARK: - Nós do Rosto Kawaii
    private let faceContainer = SKNode()
    private let leftBlushNode = SKShapeNode(ellipseOf: CGSize(width: 14, height: 9))
    private let rightBlushNode = SKShapeNode(ellipseOf: CGSize(width: 14, height: 9))
    private let leftEyeNode = SKShapeNode()
    private let rightEyeNode = SKShapeNode()
    private let leftSparkleNode = SKShapeNode(circleOfRadius: 1.7)
    private let rightSparkleNode = SKShapeNode(circleOfRadius: 1.7)
    private let mouthNode = SKShapeNode()

    // MARK: - Estado Físico 2D (Oscilador Harmônico Subamortecido 360°)
    var isDragging: Bool = false
    var targetTouchOffset: CGSize = .zero
    private var currentTouchOffset: CGSize = .zero
    private var touchVelocity: CGSize = .zero

    // Animação de gota de Snack
    private var snackProgress: Double = -1.0

    // Estado vindo do modelo SwiftUI
    var blendK: Float = 30.0
    var bodyRGB: SIMD3<Float> = SIMD3<Float>(1.0, 0.48, 0.78)
    var accentRGB: SIMD3<Float> = SIMD3<Float>(1.0, 0.22, 0.42)
    var pettingTarget: Float = 0.0
    private var smoothedPetting: Float = 0.0

    private var lastUpdateTime: TimeInterval = 0
    private var nextBlinkTime: TimeInterval = 2.5
    private var blinkDuration: TimeInterval = 0.16

    var onTick: ((Double) -> Void)?

    override func sceneDidLoad() {
        super.sceneDidLoad()
        backgroundColor = UIColor(red: 0.04, green: 0.05, blue: 0.10, alpha: 1.0)
        scaleMode = .resizeFill
        anchorPoint = CGPoint(x: 0.5, y: 0.5)

        setupBackgroundNodes()
        setupJellyBodyNodes()
        setupKawaiiFaceNodes()
    }

    private func setupBackgroundNodes() {
        bgOrb1Node.strokeColor = .clear
        bgOrb1Node.blendMode = .add
        bgOrb1Node.zPosition = -10
        addChild(bgOrb1Node)

        bgOrb2Node.strokeColor = .clear
        bgOrb2Node.blendMode = .add
        bgOrb2Node.zPosition = -9
        addChild(bgOrb2Node)

        bgGridNode.strokeColor = UIColor(white: 1.0, alpha: 0.055)
        bgGridNode.lineWidth = 1.0
        bgGridNode.zPosition = -8
        addChild(bgGridNode)
        rebuildGridPath()
    }

    private func setupJellyBodyNodes() {
        outerGlowNode.strokeColor = .clear
        outerGlowNode.blendMode = .add
        outerGlowNode.zPosition = 0
        addChild(outerGlowNode)

        for ear in [leftEarNode, rightEarNode] {
            ear.lineWidth = 1.8
            ear.zPosition = 1
            addChild(ear)
        }

        membraneBridgeNode.lineWidth = 1.5
        membraneBridgeNode.zPosition = 2
        addChild(membraneBridgeNode)

        touchBlobNode.lineWidth = 1.8
        touchBlobNode.zPosition = 3
        addChild(touchBlobNode)

        snackDropNode.lineWidth = 1.5
        snackDropNode.zPosition = 4
        snackDropNode.isHidden = true
        addChild(snackDropNode)

        mainBodyNode.lineWidth = 2.2
        mainBodyNode.zPosition = 5
        addChild(mainBodyNode)

        innerRimNode.fillColor = .clear
        innerRimNode.lineWidth = 1.5
        innerRimNode.zPosition = 6
        addChild(innerRimNode)

        specularHighlightNode.strokeColor = .clear
        specularHighlightNode.fillColor = UIColor(white: 1.0, alpha: 0.52)
        specularHighlightNode.zPosition = 7
        addChild(specularHighlightNode)
    }

    private func setupKawaiiFaceNodes() {
        faceContainer.zPosition = 10
        addChild(faceContainer)

        let blushColor = UIColor(red: 1.0, green: 0.30, blue: 0.55, alpha: 0.50)
        for blush in [leftBlushNode, rightBlushNode] {
            blush.fillColor = blushColor
            blush.strokeColor = .clear
            faceContainer.addChild(blush)
        }
        leftBlushNode.position = CGPoint(x: -18.5, y: -4.5)
        rightBlushNode.position = CGPoint(x: 18.5, y: -4.5)

        let featureDark = UIColor(red: 0.10, green: 0.05, blue: 0.16, alpha: 0.94)
        for eye in [leftEyeNode, rightEyeNode] {
            eye.fillColor = featureDark
            eye.strokeColor = featureDark
            eye.lineWidth = 2.6
            eye.lineCap = .round
            faceContainer.addChild(eye)
        }
        leftEyeNode.position = CGPoint(x: -11.5, y: 2.5)
        rightEyeNode.position = CGPoint(x: 11.5, y: 2.5)

        for sparkle in [leftSparkleNode, rightSparkleNode] {
            sparkle.fillColor = .white
            sparkle.strokeColor = .clear
        }
        leftSparkleNode.position = CGPoint(x: -1.4, y: 1.5)
        rightSparkleNode.position = CGPoint(x: -1.4, y: 1.5)
        leftEyeNode.addChild(leftSparkleNode)
        rightEyeNode.addChild(rightSparkleNode)

        mouthNode.strokeColor = featureDark
        mouthNode.fillColor = .clear
        mouthNode.lineWidth = 2.4
        mouthNode.lineCap = .round
        faceContainer.addChild(mouthNode)
    }

    override func didChangeSize(_ oldSize: CGSize) {
        super.didChangeSize(oldSize)
        rebuildGridPath()
    }

    private func rebuildGridPath() {
        let w = max(size.width, 180)
        let h = max(size.height, 180)
        let path = CGMutablePath()
        let step: CGFloat = 20.0
        var x = -w * 0.5
        while x <= w * 0.5 {
            path.move(to: CGPoint(x: x, y: -h * 0.5))
            path.addLine(to: CGPoint(x: x, y: h * 0.5))
            x += step
        }
        var y = -h * 0.5
        while y <= h * 0.5 {
            path.move(to: CGPoint(x: -w * 0.5, y: y))
            path.addLine(to: CGPoint(x: w * 0.5, y: y))
            y += step
        }
        bgGridNode.path = path
    }

    /// Dispara uma gota gelatinosa do topo da tela que cai e se funde ao bichinho
    func triggerSnackDrop() {
        snackProgress = 0.0
        touchVelocity.height -= 190.0
    }

    /// Impulso rápido quando o usuário dá um toque curto (carinho rápido)
    func triggerTapJiggle(at point: CGPoint) {
        let center = CGPoint(x: size.width * 0.5, y: size.height * 0.52)
        let dx = point.x - center.x
        let dy = point.y - center.y
        touchVelocity.width += dx * 6.5
        touchVelocity.height += (dy == 0 ? -160.0 : dy * 6.5)
    }

    override func update(_ currentTime: TimeInterval) {
        let dt: Double
        if lastUpdateTime == 0 {
            dt = 1.0 / 60.0
        } else {
            dt = min(max(currentTime - lastUpdateTime, 1.0 / 240.0), 1.0 / 20.0)
        }
        lastUpdateTime = currentTime

        onTick?(dt)

        let minDim = max(min(size.width, size.height), 160.0)

        // 1. Integração da mola subamortecida 360° (Spring-Damper Oscillator)
        if isDragging {
            let followRate = min(1.0, dt * 24.0)
            let prevOffset = currentTouchOffset
            currentTouchOffset.width += (targetTouchOffset.width - currentTouchOffset.width) * followRate
            currentTouchOffset.height += (targetTouchOffset.height - currentTouchOffset.height) * followRate
            touchVelocity.width = (currentTouchOffset.width - prevOffset.width) / dt * 0.4
            touchVelocity.height = (currentTouchOffset.height - prevOffset.height) / dt * 0.4
        } else {
            let stiffness: Double = 210.0
            let damping: Double = 11.5
            let ax = -stiffness * currentTouchOffset.width - damping * touchVelocity.width
            let ay = -stiffness * currentTouchOffset.height - damping * touchVelocity.height

            touchVelocity.width += ax * dt
            touchVelocity.height += ay * dt
            currentTouchOffset.width += touchVelocity.width * dt
            currentTouchOffset.height += touchVelocity.height * dt
        }

        // Converte coordenadas de toque do SwiftUI (Y para baixo) para SpriteKit (Y para cima)
        let skOffset = CGPoint(x: currentTouchOffset.width, y: -currentTouchOffset.height)

        // 2. Cores Liquid Glass
        let bodyUIColor = UIColor(
            red: CGFloat(bodyRGB.x),
            green: CGFloat(bodyRGB.y),
            blue: CGFloat(bodyRGB.z),
            alpha: 0.86
        )
        let accentUIColor = UIColor(
            red: CGFloat(accentRGB.x),
            green: CGFloat(accentRGB.y),
            blue: CGFloat(accentRGB.z),
            alpha: 0.82
        )
        let rimColor = UIColor(
            red: min(1.0, CGFloat(bodyRGB.x) * 0.45 + 0.55),
            green: min(1.0, CGFloat(bodyRGB.y) * 0.45 + 0.55),
            blue: min(1.0, CGFloat(bodyRGB.z) * 0.45 + 0.55),
            alpha: 0.85
        )

        // 3. Animação dos orbes de fundo
        let t = CGFloat(currentTime)
        bgOrb1Node.position = CGPoint(x: cos(t * 0.7) * 26.0 - 20.0, y: sin(t * 0.9) * 20.0 + 18.0)
        bgOrb1Node.fillColor = bodyUIColor.withAlphaComponent(0.18)
        bgOrb2Node.position = CGPoint(x: sin(t * 0.6) * 24.0 + 22.0, y: cos(t * 0.8) * 18.0 - 16.0)
        bgOrb2Node.fillColor = accentUIColor.withAlphaComponent(0.16)

        // 4. Respiração + Squash & Stretch do corpo principal
        let breath = sin(t * 2.6) * 1.8
        let stretchX = abs(skOffset.x) * 0.14 - abs(skOffset.y) * 0.08
        let stretchY = abs(skOffset.y) * 0.14 - abs(skOffset.x) * 0.08

        let baseHalfW = minDim * 0.215
        let baseHalfH = minDim * 0.190
        let halfW = max(20.0, baseHalfW + breath + stretchX)
        let halfH = max(18.0, baseHalfH - breath * 0.7 + stretchY)
        let cornerRadius = min(halfW, halfH) * 0.88

        let petCenter = CGPoint(
            x: skOffset.x * 0.18,
            y: -size.height * 0.03 + skOffset.y * 0.18
        )

        let bodyRect = CGRect(x: -halfW, y: -halfH, width: halfW * 2, height: halfH * 2)
        mainBodyNode.path = CGPath(
            roundedRect: bodyRect,
            cornerWidth: cornerRadius,
            cornerHeight: cornerRadius,
            transform: nil
        )
        mainBodyNode.position = petCenter
        mainBodyNode.fillColor = bodyUIColor
        mainBodyNode.strokeColor = rimColor

        // Brilho Fresnel interno e reflexo especular Blinn-Phong no topo
        let innerRect = bodyRect.insetBy(dx: 3.0, dy: 3.0)
        innerRimNode.path = CGPath(
            roundedRect: innerRect,
            cornerWidth: max(4, cornerRadius - 3),
            cornerHeight: max(4, cornerRadius - 3),
            transform: nil
        )
        innerRimNode.position = petCenter
        innerRimNode.strokeColor = UIColor(white: 1.0, alpha: 0.35)

        let specRect = CGRect(x: -halfW * 0.52, y: halfH * 0.32, width: halfW * 0.72, height: halfH * 0.32)
        specularHighlightNode.path = CGPath(ellipseIn: specRect, transform: nil)
        specularHighlightNode.position = petCenter
        specularHighlightNode.zRotation = 0.22

        // Brilho externo atmosférico
        let glowRect = bodyRect.insetBy(dx: -12, dy: -12)
        outerGlowNode.path = CGPath(
            roundedRect: glowRect,
            cornerWidth: cornerRadius + 10,
            cornerHeight: cornerRadius + 10,
            transform: nil
        )
        outerGlowNode.position = petCenter
        outerGlowNode.fillColor = bodyUIColor.withAlphaComponent(0.18)

        // 5. Orelhinhas animadas
        let earWiggle = sin(t * 2.8) * 2.2
        leftEarNode.position = CGPoint(
            x: petCenter.x - halfW * 0.58 - earWiggle * 0.4,
            y: petCenter.y + halfH + 3.0 - earWiggle
        )
        rightEarNode.position = CGPoint(
            x: petCenter.x + halfW * 0.58 - earWiggle * 0.4,
            y: petCenter.y + halfH + 3.0 + earWiggle
        )
        for ear in [leftEarNode, rightEarNode] {
            ear.fillColor = bodyUIColor
            ear.strokeColor = rimColor
        }

        // 6. Esfera de toque e ponte de membrana elástica (controlada por crownTension / blendK)
        let maxPull = minDim * 0.34
        let dist = hypot(skOffset.x, skOffset.y)
        let clampedTouch: CGPoint
        if dist > maxPull && dist > 0 {
            let scale = maxPull / dist
            clampedTouch = CGPoint(x: skOffset.x * scale, y: -size.height * 0.03 + skOffset.y * scale)
        } else {
            clampedTouch = CGPoint(x: skOffset.x, y: -size.height * 0.03 + skOffset.y)
        }

        let touchRadius = minDim * 0.135
        let tensionScale = CGFloat((blendK - 14.0) / (52.0 - 14.0))
        touchBlobNode.position = clampedTouch
        touchBlobNode.fillColor = accentUIColor
        touchBlobNode.strokeColor = rimColor
        touchBlobNode.setScale(0.85 + tensionScale * 0.30)

        updateMembraneBridge(
            from: petCenter,
            bodyRadius: min(halfW, halfH) * 0.78,
            to: clampedTouch,
            touchRadius: touchRadius * (0.85 + tensionScale * 0.30),
            tensionFactor: tensionScale,
            fillColor: accentUIColor,
            strokeColor: rimColor
        )

        // 7. Gota de Snack caindo do topo
        if snackProgress >= 0.0 {
            snackDropNode.isHidden = false
            snackProgress += dt * 1.45
            if snackProgress >= 1.0 {
                snackProgress = -1.0
                snackDropNode.isHidden = true
                touchVelocity.height += 150.0
            } else {
                let p = CGFloat(snackProgress)
                let eased = p * p * (3.0 - 2.0 * p)
                let startY = size.height * 0.42
                let currentY = startY + (petCenter.y - startY) * eased
                snackDropNode.position = CGPoint(x: petCenter.x, y: currentY)
                snackDropNode.setScale(1.0 - p * 0.35)
                snackDropNode.fillColor = accentUIColor
                snackDropNode.strokeColor = rimColor
            }
        } else {
            snackDropNode.isHidden = true
        }

        // 8. Rosto Kawaii acompanhando a deformação elástica
        let rate = Float(min(1.0, dt * 8.0))
        smoothedPetting += (pettingTarget - smoothedPetting) * rate

        let pullOffset = CGPoint(
            x: (clampedTouch.x - petCenter.x) * 0.28,
            y: (clampedTouch.y - petCenter.y) * 0.28
        )
        faceContainer.position = CGPoint(
            x: petCenter.x + pullOffset.x,
            y: petCenter.y + pullOffset.y - sin(t * 3.0) * 1.2
        )

        let blushAlpha = CGFloat(0.42 + smoothedPetting * 0.35)
        leftBlushNode.fillColor = UIColor(red: 1.0, green: 0.30, blue: 0.55, alpha: blushAlpha)
        rightBlushNode.fillColor = UIColor(red: 1.0, green: 0.30, blue: 0.55, alpha: blushAlpha)

        var blinkValue: CGFloat = 0.0
        if currentTime >= nextBlinkTime {
            let elapsed = currentTime - nextBlinkTime
            if elapsed <= blinkDuration {
                let phase = elapsed / blinkDuration
                blinkValue = CGFloat(sin(phase * .pi))
            } else {
                nextBlinkTime = currentTime + Double.random(in: 2.4...4.8)
            }
        }

        updateEyesAndMouth(petting: CGFloat(smoothedPetting), blink: blinkValue)
    }

    private func updateMembraneBridge(
        from a: CGPoint,
        bodyRadius rA: CGFloat,
        to b: CGPoint,
        touchRadius rB: CGFloat,
        tensionFactor: CGFloat,
        fillColor: UIColor,
        strokeColor: UIColor
    ) {
        let dx = b.x - a.x
        let dy = b.y - a.y
        let d = hypot(dx, dy)
        guard d > 4.0 else {
            membraneBridgeNode.path = nil
            return
        }

        let ux = dx / d
        let uy = dy / d
        let nx = -uy
        let ny = ux

        let widthScale = 0.55 + tensionFactor * 0.38
        let wA = rA * widthScale
        let wB = rB * widthScale
        let mid = CGPoint(x: (a.x + b.x) * 0.5, y: (a.y + b.y) * 0.5)
        let neckFactor = max(0.28, 0.72 - d / 160.0) * (0.75 + tensionFactor * 0.45)
        let wMid = min(wA, wB) * neckFactor

        let pA1 = CGPoint(x: a.x + nx * wA, y: a.y + ny * wA)
        let pA2 = CGPoint(x: a.x - nx * wA, y: a.y - ny * wA)
        let pB1 = CGPoint(x: b.x + nx * wB, y: b.y + ny * wB)
        let pB2 = CGPoint(x: b.x - nx * wB, y: b.y - ny * wB)
        let ctrl1 = CGPoint(x: mid.x + nx * wMid, y: mid.y + ny * wMid)
        let ctrl2 = CGPoint(x: mid.x - nx * wMid, y: mid.y - ny * wMid)

        let path = CGMutablePath()
        path.move(to: pA1)
        path.addQuadCurve(to: pB1, control: ctrl1)
        path.addLine(to: pB2)
        path.addQuadCurve(to: pA2, control: ctrl2)
        path.closeSubpath()

        membraneBridgeNode.path = path
        membraneBridgeNode.fillColor = fillColor
        membraneBridgeNode.strokeColor = strokeColor
    }

    private func updateEyesAndMouth(petting: CGFloat, blink: CGFloat) {
        if petting > 0.35 {
            // Olhinhos felizes em arco (^ ^)
            let arc = CGMutablePath()
            arc.move(to: CGPoint(x: -4.8, y: -1.2))
            arc.addQuadCurve(to: CGPoint(x: 4.8, y: -1.2), control: CGPoint(x: 0, y: 4.2))
            for eye in [leftEyeNode, rightEyeNode] {
                eye.path = arc
                eye.fillColor = .clear
            }
            leftSparkleNode.isHidden = true
            rightSparkleNode.isHidden = true
        } else {
            let eyeH = max(1.2, 9.6 * (1.0 - blink * 0.86))
            let eyeRect = CGRect(x: -4.3, y: -eyeH * 0.5, width: 8.6, height: eyeH)
            let eyePath = CGPath(ellipseIn: eyeRect, transform: nil)
            let featureDark = UIColor(red: 0.10, green: 0.05, blue: 0.16, alpha: 0.94)
            for eye in [leftEyeNode, rightEyeNode] {
                eye.path = eyePath
                eye.fillColor = featureDark
            }
            let showSparkle = blink < 0.45
            leftSparkleNode.isHidden = !showSparkle
            rightSparkleNode.isHidden = !showSparkle
        }

        // Boquinha sorridente dinâmica
        let halfMouthW = 4.2 + petting * 1.8
        let smileDepth = 2.6 + petting * 1.8
        let mouthPath = CGMutablePath()
        mouthPath.move(to: CGPoint(x: -halfMouthW, y: -3.2))
        mouthPath.addQuadCurve(
            to: CGPoint(x: halfMouthW, y: -3.2),
            control: CGPoint(x: 0, y: -3.2 - smileDepth)
        )
        mouthNode.path = mouthPath
    }
}

/// View SwiftUI que encapsula a cena de nós nativos do SpriteKit e reconhece gestos de carinho em 360°.
struct JellyPetMembraneView: View {
    @Bindable var petState: JellyPetState
    @Binding var snackTriggerCount: Int

    @State private var scene: JellyPetShaderScene = {
        let s = JellyPetShaderScene(size: CGSize(width: 184, height: 184))
        return s
    }()

    var body: some View {
        GeometryReader { proxy in
            let size = proxy.size
            let center = CGPoint(x: size.width * 0.5, y: size.height * 0.53)

            ZStack {
                SpriteView(scene: scene, preferredFramesPerSecond: 60)
                    .ignoresSafeArea()

                // Camada de partículas de coração flutuantes quando o usuário faz carinho
                ForEach(petState.floatingHearts) { heart in
                    Image(systemName: heart.symbol)
                        .font(.system(size: 14 * heart.scale, weight: .bold))
                        .foregroundStyle(
                            LinearGradient(
                                colors: [.white, petState.essence.uiColor, petState.essence.accentUIColor],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                        )
                        .shadow(color: petState.essence.uiColor.opacity(0.8), radius: 4)
                        .position(x: heart.x, y: heart.y)
                        .transition(.asymmetric(
                            insertion: .scale(scale: 0.3).combined(with: .opacity),
                            removal: .offset(y: -22).combined(with: .opacity)
                        ))
                }
            }
            .animation(.spring(response: 0.4, dampingFraction: 0.65), value: petState.floatingHearts.count)
            .contentShape(Rectangle())
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { value in
                        let offset = CGSize(
                            width: value.location.x - center.x,
                            height: value.location.y - center.y
                        )
                        scene.isDragging = true
                        scene.targetTouchOffset = offset
                        petState.registerPetting(at: value.location, in: size)
                    }
                    .onEnded { value in
                        let dragDist = hypot(value.translation.width, value.translation.height)
                        if dragDist < 6 {
                            scene.triggerTapJiggle(at: value.location)
                        }
                        scene.isDragging = false
                        scene.targetTouchOffset = .zero
                        petState.endPetting()
                    }
            )
            .onAppear {
                scene.size = size
                syncSceneParameters()
                scene.onTick = { dt in
                    petState.tick(deltaTime: dt)
                    syncSceneParameters()
                }
            }
            .onChange(of: size) { _, newSize in
                scene.size = newSize
            }
            .onChange(of: snackTriggerCount) { _, _ in
                scene.triggerSnackDrop()
                petState.feedJellyDrop(in: size)
            }
        }
    }

    private func syncSceneParameters() {
        scene.blendK = Float(petState.crownTension)
        scene.bodyRGB = petState.essence.bodyRGB
        scene.accentRGB = petState.essence.accentRGB
        scene.pettingTarget = Float(petState.pettingIntensity)
    }
}
