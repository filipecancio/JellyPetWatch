import Foundation
import SpriteKit

/// Shader GPU (Metal via `SKShader` para compatibilidade nativa com watchOS) que implementa
/// exatamente a mesma matemática de `membrana-ios`:
/// - Primitivas **Signed Distance Field (SDF)**: corpo arredondado (`sdRoundBox`), orelhinhas gelatinosas e esfera de toque/carinho (`sdCircle`)
/// - **Polynomial Smooth Minimum Quadrático (`smin`)** de Inigo Quilez retornando `(distância, blend)`
/// - **Gradiente 2D Analítico ($\nabla d$)** por diferenças finitas para reconstruir a normal 3D da cúpula líquida
/// - **Óptica Liquid Glass**: refração real do fundo com dispersão cromática R/G/B, iluminação especular *Blinn-Phong* e borda *Fresnel*
/// - **Rosto Kawaii Gelatinoso**: olhinhos que piscam e sorriem (`^ ^`) ao receber carinho, bochechas coradas e boquinha que acompanham a deformação elástica.
enum JellyPetSDFShader {
    static let fragmentSource: String = """
    void main() {
        vec2 position = vec2(v_tex_coord.x * u_size.x, (1.0 - v_tex_coord.y) * u_size.y);

        float earWiggle = sin(u_anim_time * 2.8) * 2.2;
        vec2 earPosL = u_pet_center + vec2(-u_pet_half_size.x * 0.58 - earWiggle * 0.4, -u_pet_half_size.y - 4.0 + earWiggle);
        vec2 earPosR = u_pet_center + vec2( u_pet_half_size.x * 0.58 - earWiggle * 0.4, -u_pet_half_size.y - 4.0 - earWiggle);

        float safeK = max(u_blend_k, 0.001);
        float earK = 14.0;
        float snackK = 22.0;

        float dist = 0.0;
        float blend = 0.0;
        float distX = 0.0;
        float distY = 0.0;

        // Avalia o campo SDF + smin em (position), (position + dx) e (position + dy)
        for (int i = 0; i < 3; ++i) {
            vec2 pt = position;
            if (i == 1) {
                pt = position + vec2(1.0, 0.0);
            } else if (i == 2) {
                pt = position + vec2(0.0, 1.0);
            }

            // 1. Corpo arredondado (sdRoundBox)
            vec2 q = abs(pt - u_pet_center) - u_pet_half_size + vec2(u_pet_radius);
            float dBody = min(max(q.x, q.y), 0.0) + length(max(q, vec2(0.0))) - u_pet_radius;

            // 2. Orelhinhas fundidas com smin (k = 14.0)
            float dEarL = length(pt - earPosL) - 10.5;
            float hL = max(earK - abs(dBody - dEarL), 0.0) / earK;
            float dCreature = min(dBody, dEarL) - hL * hL * earK * 0.25;

            float dEarR = length(pt - earPosR) - 10.5;
            float hR = max(earK - abs(dCreature - dEarR), 0.0) / earK;
            dCreature = min(dCreature, dEarR) - hR * hR * earK * 0.25;

            // 3. Gota de Snack fundida com smin (k = 22.0)
            if (u_snack_radius > 0.5) {
                float dSnack = length(pt - u_snack_center) - u_snack_radius;
                float hS = max(snackK - abs(dCreature - dSnack), 0.0) / snackK;
                dCreature = min(dCreature, dSnack) - hS * hS * snackK * 0.25;
            }

            // 4. Esfera interativa de carinho fundida com smin (k = u_blend_k)
            float dTouch = length(pt - u_touch_center) - u_touch_radius;
            float hT = max(safeK - abs(dCreature - dTouch), 0.0) / safeK;
            float mT = hT * hT * 0.5;
            float sT = mT * safeK * 0.5;
            float dTotal = (dCreature < dTouch) ? (dCreature - sT) : (dTouch - sT);
            float bTotal = (dCreature < dTouch) ? mT : (1.0 - mT);

            if (i == 0) {
                dist = dTotal;
                blend = bTotal;
            } else if (i == 1) {
                distX = dTotal;
            } else {
                distY = dTotal;
            }
        }

        // Fundo atmosférico escuro com orbes luminosos e malha óptica Liquid Glass
        vec2 center = u_size * 0.5;
        vec2 uv = position / max(u_size, vec2(1.0));
        vec3 bgBase = mix(
            vec3(0.03, 0.04, 0.08),
            vec3(0.07, 0.08, 0.14),
            clamp(uv.y * 0.7 + uv.x * 0.3, 0.0, 1.0)
        );

        vec2 orb1 = center + vec2(cos(u_anim_time * 0.7) * 26.0 - 20.0, sin(u_anim_time * 0.9) * 20.0 - 18.0);
        vec2 orb2 = center + vec2(sin(u_anim_time * 0.6) * 24.0 + 22.0, cos(u_anim_time * 0.8) * 18.0 + 16.0);

        float glow1 = smoothstep(85.0, 4.0, length(position - orb1)) * 0.40;
        float glow2 = smoothstep(80.0, 4.0, length(position - orb2)) * 0.34;
        vec2 grid0 = abs(fract(position / 20.0 - vec2(0.5)) - vec2(0.5)) * 20.0;
        float gridAlpha0 = 1.0 - smoothstep(0.0, 1.15, min(grid0.x, grid0.y));
        vec3 bgOriginal = bgBase + u_body_color * glow1 + u_accent_color * glow2 + vec3(gridAlpha0 * 0.055);

        float aa = clamp(0.5 - dist, 0.0, 1.0);
        vec3 finalRGB = bgOriginal;

        if (aa > 0.0) {
            vec2 grad2D = normalize(vec2(distX - dist, distY - dist) + vec2(0.0001));

            float bevelThickness = 20.0;
            float edgeFactor = 1.0 - clamp(-dist / bevelThickness, 0.0, 1.0);
            float edgeCurve = edgeFactor * edgeFactor;

            float nz = sqrt(max(1.0 - edgeCurve * 0.85, 0.05));
            vec3 normal3D = normalize(vec3(grad2D * edgeCurve, nz));

            // Refração óptica do fundo com dispersão cromática R/G/B
            float refractionAmplitude = 22.0 * u_refraction * edgeCurve;
            vec2 refractOffset = -grad2D * refractionAmplitude;
            float dispersion = 0.15 * u_refraction * edgeCurve;

            vec2 posR = position + refractOffset * (1.0 + dispersion);
            vec2 posG = position + refractOffset;
            vec2 posB = position + refractOffset * (1.0 - dispersion);

            vec2 gridR = abs(fract(posR / 20.0 - vec2(0.5)) - vec2(0.5)) * 20.0;
            vec2 gridG = abs(fract(posG / 20.0 - vec2(0.5)) - vec2(0.5)) * 20.0;
            vec2 gridB = abs(fract(posB / 20.0 - vec2(0.5)) - vec2(0.5)) * 20.0;

            float rCh = bgBase.r
                      + u_body_color.r * (smoothstep(85.0, 4.0, length(posR - orb1)) * 0.40)
                      + u_accent_color.r * (smoothstep(80.0, 4.0, length(posR - orb2)) * 0.34)
                      + (1.0 - smoothstep(0.0, 1.15, min(gridR.x, gridR.y))) * 0.055;
            float gCh = bgBase.g
                      + u_body_color.g * (smoothstep(85.0, 4.0, length(posG - orb1)) * 0.40)
                      + u_accent_color.g * (smoothstep(80.0, 4.0, length(posG - orb2)) * 0.34)
                      + (1.0 - smoothstep(0.0, 1.15, min(gridG.x, gridG.y))) * 0.055;
            float bCh = bgBase.b
                      + u_body_color.b * (smoothstep(85.0, 4.0, length(posB - orb1)) * 0.40)
                      + u_accent_color.b * (smoothstep(80.0, 4.0, length(posB - orb2)) * 0.34)
                      + (1.0 - smoothstep(0.0, 1.15, min(gridB.x, gridB.y))) * 0.055;

            vec3 refractedBg = vec3(rCh, gCh, bCh);
            vec3 baseTint = mix(u_body_color, u_accent_color, blend * 0.78);

            float glassMix = clamp(u_refraction * 0.66, 0.0, 0.85);
            vec3 jellyColor = mix(baseTint, refractedBg * mix(vec3(1.0), baseTint, 0.62), glassMix);

            float coreDepth = clamp(-dist / 30.0, 0.0, 1.0);
            jellyColor += baseTint * (coreDepth * (0.18 + u_petting * 0.14));

            // Rosto Kawaii Embutido na Gelatina
            vec2 pullOffset = (u_touch_center - u_pet_center) * 0.28;
            vec2 faceCenter = u_pet_center + pullOffset + vec2(0.0, sin(u_anim_time * 3.0) * 1.2);
            vec2 fp = position - faceCenter;

            float dBlushL = length((fp - vec2(-18.5, 4.5)) * vec2(1.0, 1.35));
            float dBlushR = length((fp - vec2( 18.5, 4.5)) * vec2(1.0, 1.35));
            float blushMask = smoothstep(8.5, 1.5, min(dBlushL, dBlushR));
            vec3 blushColor = vec3(1.0, 0.30, 0.55);
            jellyColor = mix(jellyColor, blushColor, blushMask * (0.42 + u_petting * 0.35));

            vec2 eyeCenterL = vec2(-11.5, -2.5);
            vec2 eyeCenterR = vec2( 11.5, -2.5);
            vec2 epL = fp - eyeCenterL;
            vec2 epR = fp - eyeCenterR;
            vec2 ep = vec2(abs(fp.x) - 11.5, fp.y + 2.5);

            float eyeMask = 0.0;
            float highlightMask = 0.0;

            if (u_petting > 0.35) {
                float arcY = -2.2 + 0.095 * (ep.x * ep.x);
                float dHappyEye = length(vec2(max(abs(ep.x) - 4.8, 0.0), ep.y - arcY)) - 1.65;
                eyeMask = 1.0 - smoothstep(-0.5, 0.8, dHappyEye);
            } else {
                float vScale = mix(0.88, 6.5, clamp(u_blink, 0.0, 1.0));
                float dEye = length(vec2(ep.x, ep.y * vScale)) - 4.3;
                eyeMask = 1.0 - smoothstep(-0.5, 0.7, dEye);

                if (u_blink < 0.45) {
                    float dSparkleL = length(epL - vec2(-1.4, -1.5)) - 1.45;
                    float dSparkleR = length(epR - vec2(-1.4, -1.5)) - 1.45;
                    highlightMask = 1.0 - smoothstep(-0.4, 0.6, min(dSparkleL, dSparkleR));
                }
            }

            float mouthY = 4.2 - (fp.x * fp.x) * (0.045 + u_petting * 0.02);
            float dMouth = length(vec2(max(abs(fp.x) - (4.2 + u_petting * 1.6), 0.0), fp.y - mouthY)) - 1.35;
            float mouthMask = 1.0 - smoothstep(-0.5, 0.7, dMouth);

            vec3 featureDark = vec3(0.10, 0.05, 0.16);
            jellyColor = mix(jellyColor, featureDark, clamp(eyeMask + mouthMask, 0.0, 1.0) * 0.92);
            jellyColor = mix(jellyColor, vec3(1.0), highlightMask * 0.96);

            // Iluminação Especular Blinn-Phong + Borda Fresnel Cristalina
            vec3 lightDir = normalize(vec3(-0.45, -0.65, 0.60));
            vec3 viewDir  = vec3(0.0, 0.0, 1.0);
            vec3 halfVec  = normalize(lightDir + viewDir);

            float specAngle = max(dot(normal3D, halfVec), 0.0);
            float specular  = pow(specAngle, 36.0) * 0.88;

            float fresnel = pow(edgeFactor, 2.2);
            float innerRim = smoothstep(0.0, 1.0, clamp(1.0 - abs(dist + 1.5) / 2.2, 0.0, 1.0));

            vec3 rimHighlight = mix(vec3(1.0), baseTint, 0.25) * (fresnel * 0.55 + innerRim * 0.45);
            vec3 shaded = clamp(jellyColor + rimHighlight + vec3(specular), vec3(0.0), vec3(1.0));
            finalRGB = mix(bgOriginal, shaded, aa);
        }

        gl_FragColor = vec4(finalRGB, 1.0);
    }
    """
}
