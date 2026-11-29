import Foundation
import SpriteKit

/// Carregador do shader GPU (`JellyPetSDFShader.fsh`) via `SKShader` nativo do SpriteKit.
/// Mantém toda a matemática SDF + `smin` + Liquid Glass em um arquivo de recurso `.fsh` dedicado,
/// fora do código Swift.
enum JellyPetSDFShader {
    static let shaderFileName = "JellyPetSDFShader.fsh"

    static func makeShader(uniforms: [SKUniform]) -> SKShader {
        let shader = SKShader(fileNamed: shaderFileName)
        shader.uniforms = uniforms
        return shader
    }
}
