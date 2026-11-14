import SwiftUI
import WatchKit

/// Essências visuais (temas de cores Liquid Glass) disponíveis para o bichinho Jelly.
enum JellyEssence: Int, CaseIterable, Identifiable {
    case sakuraPink = 0
    case cyanCrystal = 1
    case cosmicViolet = 2
    case mintSlime = 3

    var id: Int { rawValue }

    var name: String {
        switch self {
        case .sakuraPink: return "Sakura"
        case .cyanCrystal: return "Cristal"
        case .cosmicViolet: return "Cósmico"
        case .mintSlime: return "Menta"
        }
    }

    /// Cor principal do corpo gelatinoso (RGB normalizado 0...1)
    var bodyRGB: SIMD3<Float> {
        switch self {
        case .sakuraPink:
            return SIMD3<Float>(1.00, 0.48, 0.78)
        case .cyanCrystal:
            return SIMD3<Float>(0.18, 0.88, 1.00)
        case .cosmicViolet:
            return SIMD3<Float>(0.62, 0.40, 1.00)
        case .mintSlime:
            return SIMD3<Float>(0.25, 0.95, 0.68)
        }
    }

    /// Cor secundária do polo elástico de toque/carinho (interpolada pelo fator `blend` do `smin`)
    var accentRGB: SIMD3<Float> {
        switch self {
        case .sakuraPink:
            return SIMD3<Float>(1.00, 0.22, 0.42)
        case .cyanCrystal:
            return SIMD3<Float>(0.55, 0.32, 1.00)
        case .cosmicViolet:
            return SIMD3<Float>(0.00, 0.90, 1.00)
        case .mintSlime:
            return SIMD3<Float>(0.98, 0.82, 0.22)
        }
    }

    var uiColor: Color {
        Color(
            red: Double(bodyRGB.x),
            green: Double(bodyRGB.y),
            blue: Double(bodyRGB.z)
        )
    }

    var accentUIColor: Color {
        Color(
            red: Double(accentRGB.x),
            green: Double(accentRGB.y),
            blue: Double(accentRGB.z)
        )
    }
}

/// Partícula flutuante de carinho (coração/bolha) exibida quando o usuário acaricia o bichinho.
struct FloatingHeart: Identifiable {
    let id = UUID()
    var x: CGFloat
    var y: CGFloat
    var scale: CGFloat
    var symbol: String
}

/// Modelo reativo simples do Tamagotchi Jelly para Apple Watch.
@Observable
final class JellyPetState {
    /// Nível de afeto/felicidade (0.0 a 1.0)
    var affection: Double = 0.72

    /// Contador total de carinhos feitos
    var petCount: Int = 0

    /// Essência Liquid Glass ativa
    var essence: JellyEssence = .sakuraPink

    /// Tensão elástica da membrana (`uBlendK` no SDF `smin`), ajustável pela Digital Crown
    var crownTension: Double = 30.0

    /// Indica se o usuário está fazendo carinho agora
    var isBeingPetted: Bool = false

    /// Intensidade instantânea do carinho (0.0 a 1.0) usada para expressão feliz no shader
    var pettingIntensity: Double = 0.0

    /// Partículas flutuantes na tela
    var floatingHearts: [FloatingHeart] = []

    /// Controle de timestamp para evitar excesso de haptics contínuos no Watch
    private var lastHapticTime: TimeInterval = 0

    /// Descrição curta do humor atual para o mostrador do Apple Watch
    var moodTitle: String {
        if isBeingPetted || pettingIntensity > 0.45 {
            return "Ronronando 🫧"
        }
        switch affection {
        case 0.80...1.0:
            return "Radiante 💖"
        case 0.45..<0.80:
            return "Feliz ✨"
        case 0.20..<0.45:
            return "Quer Carinho 🥺"
        default:
            return "Carente 💧"
        }
    }

    /// Registra um gesto de carinho (toque ou arraste na membrana)
    func registerPetting(at point: CGPoint, in size: CGSize) {
        isBeingPetted = true
        pettingIntensity = 1.0
        affection = min(1.0, affection + 0.012)

        let now = Date().timeIntervalSinceReferenceDate
        if now - lastHapticTime > 0.18 {
            lastHapticTime = now
            petCount += 1
            WKInterfaceDevice.current().play(.click)
            spawnHeart(near: point, in: size)
        }
    }

    /// Finaliza o toque atual manteniendo o brilho de felicidade por um instante
    func endPetting() {
        isBeingPetted = false
    }

    /// Alimenta o bichinho com uma gota de gelatina (Snack que se funde via `smin`)
    func feedJellyDrop(in size: CGSize) {
        affection = min(1.0, affection + 0.18)
        pettingIntensity = 1.0
        petCount += 1
        WKInterfaceDevice.current().play(.success)

        let center = CGPoint(x: size.width / 2, y: size.height / 2 - 14)
        spawnHeart(near: center, in: size, symbol: "sparkles")
        spawnHeart(near: CGPoint(x: center.x + 18, y: center.y - 6), in: size, symbol: "heart.fill")
    }

    /// Alterna para a próxima essência de cor Liquid Glass
    func cycleEssence() {
        let all = JellyEssence.allCases
        let nextIndex = (essence.rawValue + 1) % all.count
        essence = all[nextIndex]
        WKInterfaceDevice.current().play(.directionUp)
    }

    /// Decaimento suave do afeto e da intensidade de carinho ao longo do tempo
    func tick(deltaTime: Double) {
        if !isBeingPetted {
            pettingIntensity = max(0.0, pettingIntensity - deltaTime * 1.1)
            affection = max(0.10, affection - deltaTime * 0.004)
        }
    }

    private func spawnHeart(near point: CGPoint, in size: CGSize, symbol: String = "heart.fill") {
        let clampedX = min(max(point.x + CGFloat.random(in: -18...18), 20), max(24, size.width - 20))
        let clampedY = min(max(point.y - 16 + CGFloat.random(in: -10...6), 24), max(28, size.height - 28))
        let heart = FloatingHeart(
            x: clampedX,
            y: clampedY,
            scale: CGFloat.random(in: 0.75...1.15),
            symbol: symbol
        )
        floatingHearts.append(heart)

        let id = heart.id
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.85) { [weak self] in
            self?.floatingHearts.removeAll { $0.id == id }
        }
    }
}

