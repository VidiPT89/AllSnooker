import SpriteKit
import simd

/// A ball lit by a shader: the number, the stripe or the dots turn with the real rotation of the ball.
final class BallNode: SKSpriteNode {
    let id: Int
    private var rotation: simd_quatf

    private static let blank: SKTexture = {
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        let image = UIGraphicsImageRenderer(size: CGSize(width: 8, height: 8), format: format).image { c in
            UIColor.white.setFill()
            c.fill(CGRect(x: 0, y: 0, width: 8, height: 8))
        }
        return SKTexture(image: image)
    }()

    private static let shared: SKShader = {
        let source = """
        void main() {
            vec2 p = (v_tex_coord * 2.0 - 1.0) * 1.05;
            float d = dot(p, p);
            float edge = 1.0 - smoothstep(0.93, 1.02, d);
            vec3 n = vec3(p, sqrt(max(0.0, 1.0 - d)));
            vec3 b = vec3(dot(a_rx, n), dot(a_ry, n), dot(a_rz, n));
            vec3 col = a_base;
            if (a_kind.x > 0.5 && a_kind.x < 1.5) {
                float band = smoothstep(0.58, 0.54, abs(b.y));
                col = mix(a_white, a_base, band);
            }
            if (a_kind.x > 1.5) {
                float m = max(max(abs(b.x), abs(b.y)), abs(b.z));
                col = mix(col, vec3(0.78, 0.07, 0.09), smoothstep(0.972, 0.980, m));
            }
            if (a_kind.y > 0.5 && abs(b.z) > 0.5) {
                vec2 f = vec2(b.z > 0.0 ? b.x : -b.x, b.y);
                float q = length(f);
                if (q < 0.47) {
                    vec4 face = texture2D(u_texture, f / 0.96 + 0.5);
                    col = mix(col, face.rgb / max(face.a, 0.001), face.a * smoothstep(0.47, 0.45, q));
                }
            }
            vec3 light = normalize(vec3(a_kind.zw, 1.15));
            float diffuse = max(dot(n, light), 0.0);
            float shade = 0.30 + 0.78 * diffuse;
            vec3 half1 = normalize(light + vec3(0.0, 0.0, 1.0));
            float spec = pow(max(dot(n, half1), 0.0), 130.0) * 0.95 + pow(max(dot(n, half1), 0.0), 18.0) * 0.16;
            float rim = pow(1.0 - n.z, 2.6);
            vec3 lit = col * shade;
            lit = mix(lit, u_cloth * 0.42, rim * 0.62);
            lit += vec3(1.0, 0.97, 0.90) * spec;
            gl_FragColor = vec4(lit * edge, edge) * v_color_mix.a;
        }
        """
        let shader = SKShader(source: source, uniforms: [SKUniform(name: "u_cloth", vectorFloat3: ClothItem.green.rgb.simd)])
        shader.attributes = [
            SKAttribute(name: "a_rx", type: .vectorFloat3), SKAttribute(name: "a_ry", type: .vectorFloat3), SKAttribute(name: "a_rz", type: .vectorFloat3),
            SKAttribute(name: "a_base", type: .vectorFloat3), SKAttribute(name: "a_white", type: .vectorFloat3), SKAttribute(name: "a_kind", type: .vectorFloat4),
        ]
        return shader
    }()

    private var kind: vector_float4

    static func setCloth(_ rgb: RGB) { shared.uniformNamed("u_cloth")?.vectorFloat3Value = rgb.simd }

    init(id: Int, look: BallLook, diameter: CGFloat) {
        self.id = id
        // A different face up for each ball, the same on every launch.
        var rng = SeededRandom(seed: UInt64(id) &* 977 &+ 13)
        rotation = simd_quatf(angle: Float(rng.range(0.1, 0.75)), axis: simd_normalize(simd_float3(Float(rng.range(-1, 1)), Float(rng.range(-1, 1)), Float(rng.range(-0.6, 0.6)))))
        let pattern: Float = look.pattern == .striped ? 1 : look.pattern == .spotted ? 2 : 0
        kind = vector_float4(pattern, look.mark == nil ? 0 : 1, 0, 0)
        let texture = look.faceImage().map { SKTexture(image: $0) } ?? BallNode.blank
        super.init(texture: texture, color: .clear, size: CGSize(width: diameter * 1.05, height: diameter * 1.05))
        shader = BallNode.shared
        setValue(SKAttributeValue(vectorFloat3: look.base.simd), forAttribute: "a_base")
        setValue(SKAttributeValue(vectorFloat3: look.white.simd), forAttribute: "a_white")
        setValue(SKAttributeValue(vectorFloat4: kind), forAttribute: "a_kind")
        writeRotation()
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { nil }

    /// `spin` is in radians, around the axes of the screen.
    func turn(by spin: simd_float3) {
        let angle = simd_length(spin)
        guard angle > 1e-5 else { return }
        rotation = simd_normalize(simd_quatf(angle: angle, axis: spin / angle) * rotation)
        writeRotation()
    }

    func light(_ x: CGFloat, _ y: CGFloat) {
        let next = vector_float4(kind.x, kind.y, Float(x), Float(y))
        guard simd_distance(next, kind) > 0.01 else { return }
        kind = next
        setValue(SKAttributeValue(vectorFloat4: kind), forAttribute: "a_kind")
    }

    private func writeRotation() {
        // Rows of the inverse rotation: from the screen to the ball.
        let m = simd_float3x3(rotation)
        setValue(SKAttributeValue(vectorFloat3: m.columns.0), forAttribute: "a_rx")
        setValue(SKAttributeValue(vectorFloat3: m.columns.1), forAttribute: "a_ry")
        setValue(SKAttributeValue(vectorFloat3: m.columns.2), forAttribute: "a_rz")
    }
}
