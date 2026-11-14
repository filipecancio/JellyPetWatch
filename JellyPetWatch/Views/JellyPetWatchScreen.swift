import SwiftUI

/// Tela principal do Tamagotchi Jelly para Apple Watch.
/// Combina a membrana gelatinosa SDF + `smin` + Liquid Glass em tela cheia com um HUD
/// minimalista projetado para o pulso.
struct JellyPetWatchScreen: View {
    @State private var petState = JellyPetState()
    @State private var snackTriggerCount: Int = 0

    var body: some View {
        ZStack {
            // 1. Bichinho Jelly Interativo em 360° (SDF + smin + Liquid Glass)
            JellyPetMembraneView(
                petState: petState,
                snackTriggerCount: $snackTriggerCount
            )
            .ignoresSafeArea()

            // 2. HUD Minimalista em estilo Liquid Glass para Apple Watch
            VStack(spacing: 0) {
                topStatusPill
                    .padding(.top, -30)

                Spacer()

                bottomActionDock
                    .padding(.bottom, -30)
            }
            .padding(.horizontal, 8)
        }
        .focusable(true)
        .digitalCrownRotation(
            $petState.crownTension,
            from: 14.0,
            through: 52.0,
            by: 1.5,
            sensitivity: .low,
            isContinuous: false,
            isHapticFeedbackEnabled: true
        )
    }

    // MARK: - Subviews (Liquid Glass Watch HUD)

    private var topStatusPill: some View {
        HStack(spacing: 6) {
            Image(systemName: petState.isBeingPetted ? "heart.circle.fill" : "heart.fill")
                .font(.system(size: 11, weight: .bold))
                .foregroundStyle(petState.essence.uiColor)
                .symbolEffect(.bounce, value: petState.petCount)

            Text(petState.moodTitle)
                .font(.system(size: 11, weight: .semibold, design: .rounded))
                .foregroundStyle(.white)
                .lineLimit(1)

            Spacer(minLength: 4)

            // Barra compacta de afeto
            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Capsule()
                        .fill(Color.white.opacity(0.16))

                    Capsule()
                        .fill(
                            LinearGradient(
                                colors: [petState.essence.uiColor, petState.essence.accentUIColor],
                                startPoint: .leading,
                                endPoint: .trailing
                            )
                        )
                        .frame(width: max(4, geo.size.width * petState.affection))
                }
            }
            .frame(width: 34, height: 6)
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 5)
        .background(
            Capsule()
                .fill(Color.black.opacity(0.45))
                .overlay(
                    Capsule()
                        .strokeBorder(
                            LinearGradient(
                                colors: [.white.opacity(0.35), petState.essence.uiColor.opacity(0.25)],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            ),
                            lineWidth: 0.75
                        )
                )
        )
    }

    private var bottomActionDock: some View {
        HStack(spacing: 8) {
            // Botão 1: Alimentar com Gota de Gelatina (funde com smin!)
            Button {
                snackTriggerCount += 1
            } label: {
                HStack(spacing: 4) {
                    Image(systemName: "drop.fill")
                        .font(.system(size: 11, weight: .bold))
                        .foregroundStyle(petState.essence.uiColor)
                    Text("Snack")
                        .font(.system(size: 11, weight: .semibold, design: .rounded))
                        .foregroundStyle(.white)
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
                .background(
                    Capsule()
                        .fill(Color.black.opacity(0.50))
                        .overlay(
                            Capsule()
                                .strokeBorder(Color.white.opacity(0.26), lineWidth: 0.75)
                        )
                )
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Dar gota de gelatina")

            // Botão 2: Trocar Essência Liquid Glass
            Button {
                withAnimation(.easeInOut(duration: 0.25)) {
                    petState.cycleEssence()
                }
            } label: {
                HStack(spacing: 4) {
                    Circle()
                        .fill(
                            LinearGradient(
                                colors: [petState.essence.uiColor, petState.essence.accentUIColor],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                        )
                        .frame(width: 8, height: 8)

                    Text(petState.essence.name)
                        .font(.system(size: 11, weight: .semibold, design: .rounded))
                        .foregroundStyle(.white.opacity(0.9))
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
                .background(
                    Capsule()
                        .fill(Color.black.opacity(0.50))
                        .overlay(
                            Capsule()
                                .strokeBorder(Color.white.opacity(0.26), lineWidth: 0.75)
                        )
                )
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Trocar cor do Jelly")
        }
    }
}

#Preview {
    JellyPetWatchScreen()
}

