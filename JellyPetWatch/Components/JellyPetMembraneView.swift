import SwiftUI
import SpriteKit
import simd

/// Cena GPU SpriteKit/Metal que atualiza os uniformes do shader SDF + `smin` + Liquid Glass a 60 FPS
/// com física de oscilador harmônico subamortecido 360° (idêntico ao `membrana-ios`).
final class JellyPetShaderScene: SKScene {
    private static let pixelTexture: SKTexture = {
        let bytes: [UInt8] = [255, 255, 255, 255]
        let data = Data(bytes)
        return SKTexture(data: data, size: CGSize(width: 1, height: 1))
    }()

    private let quadNode = SKSpriteNode(
        texture: JellyPetShaderScene.pixelTexture,
        color: .white,
        size: CGSize(width: 184, height: 184)
    )

    // Uniformes compartilhados com o shader GPU
    // Nota: `u_time` é reservado pelo SpriteKit, por isso usamos `u_anim_time`.
    private let uSize = SKUniform(name: "u_size", vectorFloat2: vector_float2(180, 180))
    private let uPetCenter = SKUniform(name: "u_pet_center", vectorFloat2: vector_float2(90, 90))
    private let uPetHalfSize = SKUniform(name: "u_pet_half_size", vectorFloat2: vector_float2(34, 30))
    private let uPetRadius = SKUniform(name: "u_pet_radius", float: 28.0)
    private let uTouchCenter = SKUniform(name: "u_touch_center", vectorFloat2: vector_float2(90, 90))
    private let uTouchRadius = SKUniform(name: "u_touch_radius", float: 22.0)
    private let uSnackCenter = SKUniform(name: "u_snack_center", vectorFloat2: vector_float2(90, -40))
    private let uSnackRadius = SKUniform(name: "u_snack_radius", float: 0.0)
    private let uBlendK = SKUniform(name: "u_blend_k", float: 30.0)
    private let uRefraction = SKUniform(name: "u_refraction", float: 0.82)
    private let uPetting = SKUniform(name: "u_petting", float: 0.0)
    private let uBlink = SKUniform(name: "u_blink", float: 0.0)
    private let uAnimTime = SKUniform(name: "u_anim_time", float: 0.0)
    private let uBodyColor = SKUniform(name: "u_body_color", vectorFloat3: vector_float3(1.0, 0.48, 0.78))
    private let uAccentColor = SKUniform(name: "u_accent_color", vectorFloat3: vector_float3(1.0, 0.22, 0.42))

    // Estado físico 2D para retorno elástico com mola subamortecida (Spring Physics)
    var isDragging: Bool = false
    var targetTouchOffset: CGSize = .zero
    private var currentTouchOffset: CGSize = .zero
    private var touchVelocity: CGSize = .zero

    // Animação de gota de Snack se fundindo via smin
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
        backgroundColor = .black
        scaleMode = .resizeFill
        anchorPoint = CGPoint(x: 0.5, y: 0.5)

        let shader = SKShader(
            source: JellyPetSDFShader.fragmentSource,
            uniforms: [
                uSize,
                uPetCenter,
                uPetHalfSize,
                uPetRadius,
                uTouchCenter,
                uTouchRadius,
                uSnackCenter,
                uSnackRadius,
                uBlendK,
                uRefraction,
                uPetting,
                uBlink,
                uAnimTime,
                uBodyColor,
                uAccentColor
            ]
        )
        quadNode.shader = shader
        quadNode.position = .zero
        quadNode.size = size
        if quadNode.parent == nil {
            addChild(quadNode)
        }
    }

    override func didChangeSize(_ oldSize: CGSize) {
        super.didChangeSize(oldSize)
        quadNode.size = size
    }

    /// Dispara uma gota gelatinosa do topo da tela que cai e se funde ao bichinho via `smin`
    func triggerSnackDrop() {
        snackProgress = 0.0
        // Dá um pequeno impulso vertical alegre na mola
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

        let w = Float(max(size.width, 1))
        let h = Float(max(size.height, 1))
        uSize.vectorFloat2Value = vector_float2(w, h)

        let center = CGPoint(x: size.width * 0.5, y: size.height * 0.53)

        // 1. Integração da mola subamortecida 360° (Spring-Damper Oscillator)
        if isDragging {
            // Segue o dedo com leve elasticidade orgânica
            let followRate = min(1.0, dt * 24.0)
            let prevOffset = currentTouchOffset
            currentTouchOffset.width += (targetTouchOffset.width - currentTouchOffset.width) * followRate
            currentTouchOffset.height += (targetTouchOffset.height - currentTouchOffset.height) * followRate
            touchVelocity.width = (currentTouchOffset.width - prevOffset.width) / dt * 0.4
            touchVelocity.height = (currentTouchOffset.height - prevOffset.height) / dt * 0.4
        } else {
            // Oscilador harmônico subamortecido para efeito jelly vibrante ao soltar
            let stiffness: Double = 210.0
            let damping: Double = 11.5
            let ax = -stiffness * currentTouchOffset.width - damping * touchVelocity.width
            let ay = -stiffness * currentTouchOffset.height - damping * touchVelocity.height

            touchVelocity.width += ax * dt
            touchVelocity.height += ay * dt
            currentTouchOffset.width += touchVelocity.width * dt
            currentTouchOffset.height += touchVelocity.height * dt
        }

        // 2. Respiração contínua + Squash & Stretch guiado pelo deslocamento elástico
        let t = Float(currentTime)
        uAnimTime.floatValue = t

        let breath = sin(t * 2.6) * 1.8
        let stretchX = Float(abs(currentTouchOffset.width) * 0.14 - abs(currentTouchOffset.height) * 0.08)
        let stretchY = Float(abs(currentTouchOffset.height) * 0.14 - abs(currentTouchOffset.width) * 0.08)

        let baseHalfW: Float = min(w, h) * 0.215
        let baseHalfH: Float = min(w, h) * 0.190
        let halfW = max(20.0, baseHalfW + breath + stretchX)
        let halfH = max(18.0, baseHalfH - breath * 0.7 + stretchY)

        // O centro do corpo acompanha parte do puxão elástico
        let petCenterX = Float(center.x + currentTouchOffset.width * 0.18)
        let petCenterY = Float(center.y + currentTouchOffset.height * 0.18)
        uPetCenter.vectorFloat2Value = vector_float2(petCenterX, petCenterY)
        uPetHalfSize.vectorFloat2Value = vector_float2(halfW, halfH)
        uPetRadius.floatValue = min(halfW, halfH) * 0.88

        // 3. Posição da Esfera de Carinho (fundida ao corpo via smin)
        let maxPull = Double(min(w, h) * 0.34)
        let dist = hypot(currentTouchOffset.width, currentTouchOffset.height)
        let clampedOffset: CGSize
        if dist > maxPull && dist > 0 {
            let scale = maxPull / dist
            clampedOffset = CGSize(width: currentTouchOffset.width * scale, height: currentTouchOffset.height * scale)
        } else {
            clampedOffset = currentTouchOffset
        }

        let touchX = Float(center.x + clampedOffset.width)
        let touchY = Float(center.y + clampedOffset.height)
        uTouchCenter.vectorFloat2Value = vector_float2(touchX, touchY)
        uTouchRadius.floatValue = min(w, h) * 0.135

        // 4. Animação da gota de Snack se fundindo via smin
        if snackProgress >= 0.0 {
            snackProgress += dt * 1.45
            if snackProgress >= 1.0 {
                snackProgress = -1.0
                uSnackRadius.floatValue = 0.0
                // Rebote elástico quando a gota termina de fundir no corpo
                touchVelocity.height += 150.0
            } else {
                let p = Float(snackProgress)
                let eased = p * p * (3.0 - 2.0 * p)
                let startY: Float = 14.0
                let currentY = startY + (petCenterY - startY) * eased
                uSnackCenter.vectorFloat2Value = vector_float2(petCenterX, currentY)
                uSnackRadius.floatValue = (1.0 - p * 0.35) * (min(w, h) * 0.085)
            }
        } else {
            uSnackRadius.floatValue = 0.0
        }

        // 5. Suavização da expressão de carinho e piscada natural dos olhos
        let rate = Float(min(1.0, dt * 8.0))
        smoothedPetting += (pettingTarget - smoothedPetting) * rate
        uPetting.floatValue = smoothedPetting

        if currentTime >= nextBlinkTime {
            let elapsed = currentTime - nextBlinkTime
            if elapsed <= blinkDuration {
                let phase = elapsed / blinkDuration
                uBlink.floatValue = Float(sin(phase * .pi))
            } else {
                uBlink.floatValue = 0.0
                nextBlinkTime = currentTime + Double.random(in: 2.4...4.8)
            }
        } else {
            uBlink.floatValue = 0.0
        }

        // 6. Parâmetros de cor e tensão Liquid Glass
        uBlendK.floatValue = blendK
        uBodyColor.vectorFloat3Value = bodyRGB
        uAccentColor.vectorFloat3Value = accentRGB
    }
}

/// View SwiftUI que encapsula o shader SDF + `smin` + Liquid Glass e reconhece gestos de carinho em 360°.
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
