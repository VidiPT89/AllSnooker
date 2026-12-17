import SpriteKit
import simd

/// Draws the table and reads the fingers. Everything it shows comes from the controller.
final class TableScene: SKScene {
    struct Style: Equatable {
        var cue: CueItem
        var cloth: ClothItem
        var balls: BallSetItem
        var colourBlind: Bool
        var reduceMotion: Bool
        var sensitivity: Double
    }

    private let controller: MatchController
    private let style: Style
    /// Space taken by the interface on each side.
    var insets = UIEdgeInsets.zero { didSet { if insets != oldValue { layoutTable() } } }

    private let root = SKNode()
    private let tableNode = SKSpriteNode()
    private let zoneNode = SKShapeNode()
    private let shadowLayer = SKNode()
    private let guideLayer = SKNode()
    private let ballLayer = SKNode()
    private let fxLayer = SKNode()
    private let cueNode = SKSpriteNode()
    private let cueShadow = SKSpriteNode()
    private let eye = SKCameraNode()
    private var balls: [Int: BallNode] = [:]
    private var shadows: [Int: SKSpriteNode] = [:]
    /// The light a fast ball leaves behind.
    private var trails: [Int: SKSpriteNode] = [:]
    private let tableShadow = SKSpriteNode(texture: TableScene.softRect)
    private var entered = false
    private var dropping: Set<Int> = []

    private let cuePath = SKShapeNode(), ghost = SKShapeNode(), targetPath = SKShapeNode(), afterPath = SKShapeNode()
    private let pocketRing = SKShapeNode(), ballRing = SKShapeNode(), handRing = SKShapeNode()

    private var unit: CGFloat = 100
    private var portrait = true
    private var artKey = ""
    private var lastTime: TimeInterval = 0
    private var revision = -1
    private var built = false
    /// What the aim lines show now, so that they are only drawn again when it changes.
    private var drawn: (guide: AimPreview, unit: CGFloat, portrait: Bool)?

    // Touches
    private var aiming: UITouch?
    private var lastAngle = 0.0
    private var touchStart = CGPoint.zero
    private var touchTime: TimeInterval = 0
    private var moved = false
    private var draggedBall: Int?
    private var pinch: (distance: CGFloat, scale: CGFloat, centre: CGPoint, position: CGPoint)?
    private var userZoomed = false
    private var lastTap: (time: TimeInterval, point: CGPoint)?

    init(controller: MatchController, style: Style) {
        self.controller = controller
        self.style = style
        super.init(size: CGSize(width: 390, height: 844))
        scaleMode = .resizeFill
        backgroundColor = .clear
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { nil }

    // MARK: Building

    override func didMove(to view: SKView) {
        view.isMultipleTouchEnabled = true
        view.allowsTransparency = true
        view.preferredFramesPerSecond = 120
        view.ignoresSiblingOrder = true
        guard !built else { return }
        built = true
        BallNode.setCloth(style.cloth.rgb)
        addChild(root)
        for (node, z) in [(tableShadow as SKNode, -1), (tableNode, 0), (zoneNode, 1), (shadowLayer, 2), (guideLayer, 3), (ballLayer, 4), (cueShadow, 6), (cueNode, 7), (fxLayer, 8)] {
            node.zPosition = CGFloat(z)
            root.addChild(node)
        }
        for node in [cuePath, targetPath, afterPath, ghost, pocketRing, ballRing, handRing] {
            node.fillColor = .clear
            node.isHidden = true
            guideLayer.addChild(node)
        }
        pocketRing.zPosition = 6
        addChild(eye)
        camera = eye
        if !style.reduceMotion { root.alpha = 0 }
        layoutTable()
        controller.begin()
    }

    override func didChangeSize(_ oldSize: CGSize) {
        super.didChangeSize(oldSize)
        layoutTable()
    }

    private func layoutTable() {
        guard built, size.width > 10, size.height > 10 else { return }
        portrait = size.height >= size.width
        let spec = controller.world.spec
        let long = CGFloat(spec.length + 2 * TableGeometry.border), wide = CGFloat(spec.width + 2 * TableGeometry.border)
        let free = CGRect(x: insets.left, y: insets.bottom, width: size.width - insets.left - insets.right, height: size.height - insets.top - insets.bottom)
        guard free.width > 20, free.height > 20 else { return }
        unit = portrait ? min(free.width / wide, free.height / long) : min(free.width / long, free.height / wide)
        root.position = CGPoint(x: free.midX, y: free.midY)

        let pixels = min(2600 / long, unit * UIScreen.main.scale * 1.35)
        let key = "\(spec.kind.rawValue)-\(style.cloth.rawValue)-\(Int(pixels))"
        if key != artKey {
            artKey = key
            tableNode.texture = SKTexture(image: TableArt.image(spec.kind, cloth: style.cloth.rgb, scale: pixels))
            let length = unit * 1.42, thickness = unit * 0.030
            cueNode.texture = SKTexture(image: TableArt.cue(style.cue, length: length, thickness: max(5, thickness)))
            cueShadow.texture = cueNode.texture
        }
        tableNode.size = CGSize(width: long * unit, height: wide * unit)
        tableNode.zRotation = portrait ? .pi / 2 : 0
        // The picture keeps its soft edge whatever the size of the table.
        let shade = CGSize(width: (portrait ? wide : long) * unit + 62, height: (portrait ? long : wide) * unit + 62)
        tableShadow.size = shade
        tableShadow.centerRect = CGRect(x: 0.4, y: 0.4, width: 0.2, height: 0.2)
        tableShadow.position = CGPoint(x: 0, y: -6)
        cueNode.size = CGSize(width: unit * 1.42, height: max(5, unit * 0.030))
        cueNode.anchorPoint = CGPoint(x: 1, y: 0.5)
        cueShadow.size = cueNode.size
        cueShadow.anchorPoint = cueNode.anchorPoint
        cueShadow.color = .black
        cueShadow.colorBlendFactor = 1
        cueShadow.alpha = 0.28
        eye.position = CGPoint(x: size.width / 2, y: size.height / 2)
        eye.setScale(1)
        userZoomed = false
        rebuildBalls()
        revision = controller.tableRevision
    }

    /// From metres on the table to points in the root node.
    private func pt(_ v: Vec) -> CGPoint {
        portrait ? CGPoint(x: -v.y * unit, y: v.x * unit) : CGPoint(x: v.x * unit, y: v.y * unit)
    }

    private func vec(_ p: CGPoint) -> Vec {
        portrait ? Vec(p.y / unit, -p.x / unit) : Vec(p.x / unit, p.y / unit)
    }

    /// The same turn for directions and spins.
    private func turned(_ v: Vec) -> Vec { portrait ? Vec(-v.y, v.x) : v }

    private static let shadowTexture: SKTexture = {
        let s: CGFloat = 96
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        let image = UIGraphicsImageRenderer(size: CGSize(width: s, height: s), format: format).image { r in
            let colours = [UIColor(white: 0, alpha: 0.85).cgColor, UIColor(white: 0, alpha: 0.5).cgColor, UIColor(white: 0, alpha: 0).cgColor] as CFArray
            if let g = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: colours, locations: [0, 0.52, 1]) {
                r.cgContext.drawRadialGradient(g, startCenter: CGPoint(x: s / 2, y: s / 2), startRadius: 0, endCenter: CGPoint(x: s / 2, y: s / 2), endRadius: s / 2, options: [])
            }
        }
        return SKTexture(image: image)
    }()

    private static let dust: SKTexture = {
        let s: CGFloat = 32
        let image = UIGraphicsImageRenderer(size: CGSize(width: s, height: s)).image { r in
            let colours = [UIColor(white: 1, alpha: 1).cgColor, UIColor(white: 1, alpha: 0).cgColor] as CFArray
            if let g = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: colours, locations: [0, 1]) {
                r.cgContext.drawRadialGradient(g, startCenter: CGPoint(x: s / 2, y: s / 2), startRadius: 0, endCenter: CGPoint(x: s / 2, y: s / 2), endRadius: s / 2, options: [])
            }
        }
        return SKTexture(image: image)
    }()

    private func rebuildBalls() {
        ballLayer.removeAllChildren()
        shadowLayer.removeAllChildren()
        balls = [:]
        shadows = [:]
        trails = [:]
        dropping = []
        for b in controller.world.balls where b.state == .table { addBall(b, pop: false) }
        placeBalls()
    }

    private func addBall(_ b: Ball, pop: Bool) {
        let d = CGFloat(controller.world.radius * 2) * unit
        let look = BallLook.of(b.id, mode: controller.mode, set: style.balls, colourBlind: style.colourBlind)
        let node = BallNode(id: b.id, look: look, diameter: d)
        let shadow = SKSpriteNode(texture: TableScene.shadowTexture)
        shadow.size = CGSize(width: d * 1.55, height: d * 1.55)
        balls[b.id] = node
        shadows[b.id] = shadow
        ballLayer.addChild(node)
        shadowLayer.addChild(shadow)
        if pop && !style.reduceMotion {
            node.setScale(0.2)
            node.alpha = 0
            node.run(.group([.fadeIn(withDuration: 0.15), .sequence([.scale(to: 1.15, duration: 0.16), .scale(to: 1, duration: 0.1)])]))
        }
    }

    // MARK: Frame

    override func update(_ currentTime: TimeInterval) {
        let dt = lastTime == 0 ? 0 : min(0.1, currentTime - lastTime)
        lastTime = currentTime
        guard built else { return }
        controller.tick(dt)
        if revision != controller.tableRevision {
            revision = controller.tableRevision
            reconcile()
        }
        if !entered { enter() }
        turnBalls()
        placeBalls()
        placeCue()
        drawGuide()
        runEffects()
        moveCamera(dt)
    }

    /// The lamp comes on, the table settles and the balls land one by one.
    private func enter() {
        entered = true
        guard !style.reduceMotion else { return }
        root.setScale(0.93)
        let settle = SKAction.group([.fadeIn(withDuration: 0.35), .scale(to: 1, duration: 0.5)])
        settle.timingMode = .easeOut
        root.run(settle)
        for (k, id) in balls.keys.sorted().enumerated() {
            guard let node = balls[id], let shadow = shadows[id] else { continue }
            let wait = SKAction.wait(forDuration: 0.18 + 0.022 * Double(k))
            node.alpha = 0
            node.setScale(1.19)
            node.run(.sequence([wait, .group([.fadeIn(withDuration: 0.1), .sequence([.scale(to: 0.94, duration: 0.16), .scale(to: 1, duration: 0.08)])])]))
            shadow.setScale(0.1)
            shadow.run(.sequence([wait, .scale(to: 1, duration: 0.2)]))
        }
    }

    /// After respots, frames and replays: adds what came back and removes what is gone.
    private func reconcile() {
        let alive = Set(controller.world.balls.filter { $0.state == .table }.map(\.id))
        for id in balls.keys where !alive.contains(id) { removeBall(id) }
        dropping.subtract(alive)
        for b in controller.world.balls where b.state == .table && balls[b.id] == nil { addBall(b, pop: true) }
    }

    private func removeBall(_ id: Int) {
        guard !dropping.contains(id) else { return }
        balls[id]?.removeFromParent()
        shadows[id]?.removeFromParent()
        trails[id]?.removeFromParent()
        balls[id] = nil
        shadows[id] = nil
        trails[id] = nil
    }

    private func turnBalls() {
        let steps = controller.stepsThisFrame
        guard steps > 0 else { return }
        let t = World.dt * Double(steps)
        for b in controller.world.balls where b.state == .table && b.moving {
            let roll = turned(b.roll)
            balls[b.id]?.turn(by: simd_float3(Float(roll.x * t), Float(roll.y * t), Float(max(-9, min(9, b.side)) * t)))
        }
    }

    private func placeBalls() {
        let world = controller.world
        let d = CGFloat(world.radius * 2) * unit
        let half = CGFloat(world.spec.halfLength) * unit
        for (i, b) in world.balls.enumerated() {
            guard b.state == .table, let node = balls[b.id], !dropping.contains(b.id) else {
                if b.state == .off { removeBall(b.id) }
                continue
            }
            let from = i < controller.previous.count ? controller.previous[i] : b.pos
            let p = pt(from + (b.pos - from) * controller.blend)
            node.position = p
            // Off the cloth, after an overhit break.
            let lift = b.air > 0 ? CGFloat(sin(.pi * b.air / 0.6)) : 0
            if b.air > 0 { node.setScale(1 + lift * 0.35) } else if node.xScale > 1.2 { node.setScale(1) }
            if let shadow = shadows[b.id] {
                // The lamp hangs over the middle: shadows lean outwards.
                let lean = d * (0.10 + 0.5 * lift)
                shadow.position = CGPoint(x: p.x + p.x / half * lean * 1.4, y: p.y + p.y / half * lean * 1.4 - d * 0.05)
                shadow.alpha = 0.62 - lift * 0.3
            }
            node.light(-p.x / half * 0.75, -p.y / half * 0.75 + 0.18)
            trail(b, at: p, d)
        }
    }

    private func trail(_ b: Ball, at p: CGPoint, _ d: CGFloat) {
        let speed = b.moving && !style.reduceMotion ? b.vel.length : 0
        guard speed > 0.7 else {
            trails[b.id]?.isHidden = true
            return
        }
        let node: SKSpriteNode
        if let old = trails[b.id] { node = old } else {
            node = SKSpriteNode(texture: TableScene.streak)
            node.anchorPoint = CGPoint(x: 1, y: 0.5)
            node.color = BallLook.of(b.id, mode: controller.mode, set: style.balls, colourBlind: false).base.lighter(0.35).ui
            node.colorBlendFactor = 1
            node.blendMode = .add
            node.zPosition = 0.5
            shadowLayer.addChild(node)
            trails[b.id] = node
        }
        let way = turned(b.vel)
        node.isHidden = false
        node.position = p
        node.zRotation = CGFloat(way.angle)
        node.size = CGSize(width: d * 0.5 + unit * CGFloat(min(0.55, speed * 0.075)), height: d * 0.92)
        node.alpha = CGFloat(min(0.75, (speed - 0.7) * 0.32))
    }

    /// Bright at the head, gone at the tail.
    private static let streak: SKTexture = {
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        let w = 128, h = 32
        let image = UIGraphicsImageRenderer(size: CGSize(width: w, height: h), format: format).image { r in
            for y in 0..<h {
                let side = 1 - abs(Double(y) + 0.5 - Double(h) / 2) / (Double(h) / 2)
                for x in stride(from: 0, to: w, by: 2) {
                    let k = Double(x) / Double(w)
                    r.cgContext.setFillColor(UIColor(white: 1, alpha: k * k * min(1, side * 1.6)).cgColor)
                    r.cgContext.fill(CGRect(x: x, y: y, width: 2, height: 1))
                }
            }
        }
        return SKTexture(image: image)
    }()

    private static let softRect: SKTexture = {
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        let image = UIGraphicsImageRenderer(size: CGSize(width: 200, height: 200), format: format).image { r in
            r.cgContext.setShadow(offset: .zero, blur: 34, color: UIColor(white: 0, alpha: 0.75).cgColor)
            UIColor(white: 0, alpha: 1).setFill()
            UIBezierPath(roundedRect: CGRect(x: 40, y: 40, width: 120, height: 120), cornerRadius: 16).fill()
        }
        return SKTexture(image: image)
    }()

    private func placeCue() {
        let c = controller
        let cue = c.world.ball(c.cueBall)
        let visible = [.aiming, .thinking, .striking].contains(c.phase) && cue?.state == .table && c.verdict == nil
        cueNode.isHidden = !visible
        cueShadow.isHidden = !visible
        guard visible, let cue else { return }
        let direction = turned(Vec(angle: c.aim))
        let r = c.world.radius
        let gap = r * 1.35 + c.pull * 0.30 * (1 - c.strikeProgress) - (c.phase == .striking ? r * 0.35 * c.strikeProgress : 0)
        // The tip follows the point picked for the spin.
        let aside = turned(Vec(angle: c.aim).perp) * (-c.across * r * 0.8)
        let at = turned(cue.pos) - direction * gap + aside
        let p = CGPoint(x: at.x * unit, y: at.y * unit)
        cueNode.position = p
        cueNode.zRotation = CGFloat(direction.angle)
        cueShadow.position = CGPoint(x: p.x + unit * 0.012, y: p.y - unit * 0.022)
        cueShadow.zRotation = cueNode.zRotation
    }

    private func drawGuide() {
        let c = controller
        let g = c.guide
        let d = CGFloat(c.world.radius) * unit
        drawLines(c.phase == .aiming && c.canAct && !g.cuePath.isEmpty ? g : nil, d)

        let calling = (c.canAct || c.isRivalTurn) && c.phase != .rolling && c.phase != .replay
        let required = c.canAct ? c.game.flatMap { $0.isOnBlack($0.turn) ? $0.requiredBlackPocket($0.turn) : nil } : nil
        if calling, let index = c.calledPocket ?? required {
            let hole = c.world.geometry.pockets[index]
            ring(pocketRing, at: pt(hole.centre), radius: CGFloat(hole.radius) * unit * 1.16, color: UIColor(hex: 0xFCBB00), width: 3)
        } else {
            pocketRing.isHidden = true
        }
        if calling, let id = c.calledBall, let b = c.world.ball(id), b.state == .table {
            ring(ballRing, at: pt(b.pos), radius: d * 1.5, color: UIColor(hex: 0xFCBB00), width: 2)
        } else {
            ballRing.isHidden = true
        }
        if c.canPlaceCue, draggedBall == nil, let b = c.world.ball(0) {
            ring(handRing, at: pt(b.pos), radius: d * 2.1, color: UIColor(hex: 0x7CD992), width: 2)
        } else if draggedBall == nil {
            handRing.isHidden = true
        }

        if let zone = c.zone, c.phase != .finished {
            let r = CGFloat(zone.radius) * unit
            if zoneNode.frame.width < r || zoneNode.position != pt(zone.centre) {
                zoneNode.path = CGPath(ellipseIn: CGRect(x: -r, y: -r, width: 2 * r, height: 2 * r), transform: nil)
                zoneNode.position = pt(zone.centre)
                zoneNode.strokeColor = UIColor(hex: 0xFCBB00, alpha: 0.95)
                zoneNode.fillColor = UIColor(hex: 0xF99C00, alpha: 0.22)
                zoneNode.lineWidth = 2
            }
            zoneNode.isHidden = false
        } else {
            zoneNode.isHidden = true
        }
    }

    private func drawLines(_ guide: AimPreview?, _ d: CGFloat) {
        guard let g = guide else {
            if drawn != nil { for node in [cuePath, targetPath, afterPath, ghost] { node.isHidden = true } }
            drawn = nil
            return
        }
        if let drawn, drawn.guide == g, drawn.unit == unit, drawn.portrait == portrait { return }
        drawn = (g, unit, portrait)

        func line(_ node: SKShapeNode, _ points: [Vec], color: UIColor, width: CGFloat, dash: [CGFloat]? = nil) {
            guard points.count > 1 else { node.isHidden = true; return }
            let path = CGMutablePath()
            path.move(to: pt(points[0]))
            for p in points.dropFirst() { path.addLine(to: pt(p)) }
            node.path = dash.map { path.copy(dashingWithPhase: 0, lengths: $0) } ?? path
            node.strokeColor = color
            node.lineWidth = width
            node.lineCap = .round
            node.isHidden = false
        }
        line(cuePath, g.cuePath, color: UIColor(white: 1, alpha: 0.85), width: 1.4)
        line(targetPath, g.targetPath, color: UIColor(hex: 0xFCBB00, alpha: 0.95), width: 2)
        line(afterPath, thin(g.cueAfter), color: UIColor(white: 1, alpha: 0.55), width: 1.2, dash: [4, 5])

        if let at = g.ghost {
            ghost.path = CGPath(ellipseIn: CGRect(x: -d, y: -d, width: 2 * d, height: 2 * d), transform: nil)
            ghost.position = pt(at)
            ghost.strokeColor = UIColor(white: 1, alpha: 0.9)
            ghost.fillColor = UIColor(white: 1, alpha: 0.14)
            ghost.lineWidth = 1.3
            ghost.isHidden = false
        } else {
            ghost.isHidden = true
        }
    }

    private func thin(_ points: [Vec]) -> [Vec] {
        guard points.count > 24 else { return points }
        let step = points.count / 20
        return points.enumerated().filter { $0.offset % step == 0 || $0.offset == points.count - 1 }.map(\.element)
    }

    private func ring(_ node: SKShapeNode, at p: CGPoint, radius: CGFloat, color: UIColor, width: CGFloat) {
        if node.isHidden || abs(node.userRadius - radius) > 0.1 {
            node.path = CGPath(ellipseIn: CGRect(x: -radius, y: -radius, width: 2 * radius, height: 2 * radius), transform: nil)
            node.userRadius = radius
        }
        node.strokeColor = color
        node.lineWidth = width
        node.position = p
        node.glowWidth = 1
        node.isHidden = false
        let wave = style.reduceMotion ? 1 : 1 + 0.05 * sin(lastTime * 5)
        node.setScale(CGFloat(wave))
    }

    // MARK: Effects

    private func runEffects() {
        guard !controller.effects.isEmpty else { return }
        let list = controller.effects
        controller.effects.removeAll()
        for e in list {
            switch e {
            case .strike(let at, let angle, let strength):
                guard !style.reduceMotion else { continue }
                let back = turned(Vec(angle: angle + .pi))
                for k in 0..<Int(3 + 12 * strength) {
                    let spread = Double(k % 5 - 2) * 0.35
                    let d = Vec(angle: back.angle + spread)
                    puff(pt(at) + CGPoint(x: back.x, y: back.y) * (CGFloat(controller.world.radius) * unit),
                         toward: CGPoint(x: d.x, y: d.y) * (unit * CGFloat(0.03 + 0.012 * Double(k % 4))), color: UIColor(hex: 0x9CC9E8), size: unit * 0.022, time: 0.45)
                }
                if strength > 0.75 { shake(strength) }
            case .cushion(let at, let strength):
                guard !style.reduceMotion, strength > 0.12 else { continue }
                // The rubber gives: a flash of light along the nose of the cushion.
                let glow = SKSpriteNode(texture: TableScene.dust)
                glow.color = .white
                glow.alpha = CGFloat(0.35 * strength)
                let side = abs(at.x) > controller.world.spec.halfLength - 0.01
                let along = unit * CGFloat(0.16 + 0.1 * strength), across = unit * 0.035
                glow.size = side != portrait ? CGSize(width: across, height: along) : CGSize(width: along, height: across)
                glow.position = pt(at)
                fxLayer.addChild(glow)
                glow.run(.sequence([.fadeOut(withDuration: 0.22), .removeFromParent()]))
            case .pocket(let ball, let index):
                dropBall(ball, index)
            case .hit(let at, let strength):
                guard !style.reduceMotion else { continue }
                sparks(at: pt(at), count: Int(2 + 9 * strength), reach: 0.05 + 0.16 * strength, color: UIColor(hex: 0xFFD66B))
            case .score(let points, let at):
                rise("+\(points)", at: pt(at))
            case .confetti:
                confetti()
            }
        }
    }

    private func dropBall(_ id: Int, _ index: Int) {
        guard let node = balls[id] else { return }
        let hole = controller.world.geometry.pockets[index]
        shadows[id]?.removeFromParent()
        trails[id]?.removeFromParent()
        shadows[id] = nil
        trails[id] = nil
        balls[id] = nil
        let target = pt(hole.centre)
        node.run(.sequence([
            .group([.move(to: target, duration: 0.13), .scale(to: 0.72, duration: 0.18), .sequence([.wait(forDuration: 0.06), .fadeAlpha(to: 0, duration: 0.14)])]),
            .removeFromParent(),
        ]))
        guard !style.reduceMotion else { return }
        let halo = SKShapeNode(circleOfRadius: CGFloat(hole.radius) * unit)
        halo.position = target
        halo.strokeColor = id == 0 ? UIColor(hex: 0xEF4444) : UIColor(hex: 0xFCBB00)
        halo.lineWidth = 2.5
        halo.fillColor = .clear
        fxLayer.addChild(halo)
        halo.run(.sequence([.group([.scale(to: 1.9, duration: 0.4), .fadeOut(withDuration: 0.4)]), .removeFromParent()]))
        if id != 0 {
            sparks(at: target, count: 14, reach: 0.22, color: BallLook.of(id, mode: controller.mode, set: style.balls, colourBlind: false).base.lighter(0.4).ui)
        }
    }

    /// Thin sparks that fly out and die, like the ones in the logo.
    private func sparks(at p: CGPoint, count: Int, reach: Double, color: UIColor) {
        for _ in 0..<count {
            let angle = CGFloat.random(in: 0...(2 * .pi)), far = unit * CGFloat(reach) * .random(in: 0.5...1.15), time = Double.random(in: 0.22...0.5)
            let n = SKSpriteNode(texture: TableScene.streak, size: CGSize(width: unit * .random(in: 0.025...0.06), height: max(1.6, unit * 0.007)))
            n.color = color
            n.colorBlendFactor = 1
            n.blendMode = .add
            n.position = p
            n.zRotation = angle
            fxLayer.addChild(n)
            let fly = SKAction.moveBy(x: cos(angle) * far, y: sin(angle) * far, duration: time)
            fly.timingMode = .easeOut
            n.run(.sequence([.group([fly, .fadeOut(withDuration: time), .scaleX(to: 0.3, duration: time)]), .removeFromParent()]))
        }
    }

    /// The points of a shot, rising from where it was made.
    private func rise(_ text: String, at p: CGPoint) {
        let base = UIFont.systemFont(ofSize: max(22, unit * 0.11), weight: .black)
        let font = base.fontDescriptor.withDesign(.rounded).map { UIFont(descriptor: $0, size: 0) } ?? base
        let n = SKLabelNode(attributedText: NSAttributedString(string: text, attributes: [.font: font, .foregroundColor: UIColor(hex: 0xFCBB00), .strokeColor: UIColor(hex: 0x3A1E00), .strokeWidth: -4]))
        n.verticalAlignmentMode = .center
        n.position = CGPoint(x: p.x * 0.82, y: p.y * 0.9)
        n.setScale(0.4)
        fxLayer.addChild(n)
        let up = SKAction.moveBy(x: 0, y: style.reduceMotion ? 0 : unit * 0.16, duration: 0.95)
        up.timingMode = .easeOut
        n.run(.sequence([.group([up, .sequence([.scale(to: 1.15, duration: 0.14), .scale(to: 1, duration: 0.1), .wait(forDuration: 0.4), .fadeOut(withDuration: 0.31)])]), .removeFromParent()]))
    }

    private func puff(_ at: CGPoint, toward: CGPoint, color: UIColor, size: CGFloat, time: TimeInterval) {
        let n = SKSpriteNode(texture: TableScene.dust)
        n.size = CGSize(width: size, height: size)
        n.color = color
        n.colorBlendFactor = 1
        n.alpha = 0.6
        n.position = at
        fxLayer.addChild(n)
        let move = SKAction.moveBy(x: toward.x, y: toward.y, duration: time)
        move.timingMode = .easeOut
        n.run(.sequence([.group([move, .scale(to: 1.8, duration: time), .fadeOut(withDuration: time)]), .removeFromParent()]))
    }

    private func confetti() {
        guard !style.reduceMotion else { return }
        let colours = [0xF99C00, 0xFCBB00, 0xF7F3EA, 0xDD7400].map { UIColor(hex: UInt32($0)) }
        for k in 0..<46 {
            let n = SKSpriteNode(color: colours[k % colours.count], size: CGSize(width: 5, height: 9))
            n.position = CGPoint(x: CGFloat.random(in: -size.width / 2...size.width / 2), y: size.height * 0.62)
            n.zRotation = .random(in: 0...6)
            fxLayer.addChild(n)
            let t = Double.random(in: 1.5...2.8)
            let fall = SKAction.moveBy(x: .random(in: -50...50), y: -size.height * 1.25, duration: t)
            fall.timingMode = .easeIn
            n.run(.sequence([.wait(forDuration: .random(in: 0...0.5)), .group([fall, .rotate(byAngle: .random(in: -9...9), duration: t), .scaleX(to: 0.3, duration: t)]), .removeFromParent()]))
        }
    }

    private func shake(_ strength: Double) {
        let d = CGFloat(2.5 * strength)
        let home = CGPoint.zero
        tableNode.run(.sequence([.move(to: CGPoint(x: d, y: -d), duration: 0.03), .move(to: CGPoint(x: -d * 0.6, y: d * 0.5), duration: 0.04), .move(to: home, duration: 0.05)]))
    }

    // MARK: Camera

    private func moveCamera(_ dt: Double) {
        guard !userZoomed, pinch == nil, !style.reduceMotion else { return }
        let home = CGPoint(x: size.width / 2, y: size.height / 2)
        var goal = home
        var scale: CGFloat = 1
        let c = controller
        if c.phase == .rolling || c.phase == .replay {
            // Leans softly towards the balls that still run.
            let moving = c.world.balls.filter { $0.moving && $0.state == .table }
            if !moving.isEmpty {
                let mass = moving.reduce(0) { $0 + $1.vel.length + 0.05 }
                let centre = moving.reduce(Vec.zero) { $0 + $1.pos * (($1.vel.length + 0.05) / mass) }
                let p = pt(centre)
                let weight: CGFloat = c.phase == .replay ? 0.5 : 0.10
                goal = CGPoint(x: home.x + p.x * weight, y: home.y + p.y * weight)
                scale = c.phase == .replay ? 0.62 : 0.97
            }
        }
        let k = CGFloat(min(1, dt * (c.phase == .replay ? 3 : 2.2)))
        eye.position = eye.position + (goal - eye.position) * k
        eye.setScale(eye.xScale + (scale - eye.xScale) * k)
    }

    private func resetCamera() {
        userZoomed = false
        let home = CGPoint(x: size.width / 2, y: size.height / 2)
        eye.run(.group([.move(to: home, duration: 0.25), .scale(to: 1, duration: 0.25)]))
    }

    private func clampCamera() {
        let s = min(1, max(0.35, eye.xScale))
        eye.setScale(s)
        let room = CGPoint(x: size.width / 2 * (1 - s), y: size.height / 2 * (1 - s))
        eye.position.x = min(size.width / 2 + room.x, max(size.width / 2 - room.x, eye.position.x))
        eye.position.y = min(size.height / 2 + room.y, max(size.height / 2 - room.y, eye.position.y))
        userZoomed = s < 0.995
    }

    // MARK: Fingers

    private func location(_ t: UITouch) -> Vec { vec(t.location(in: root)) }

    override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent?) {
        let all = activeTouches(event)
        if all.count >= 2 {
            aiming = nil
            draggedBall = nil
            let a = all[0].location(in: view), b = all[1].location(in: view)
            pinch = (max(20, hypot(a.x - b.x, a.y - b.y)), eye.xScale, CGPoint(x: (a.x + b.x) / 2, y: (a.y + b.y) / 2), eye.position)
            eye.removeAllActions()
            return
        }
        guard let t = touches.first else { return }
        aiming = t
        touchStart = t.location(in: view)
        touchTime = t.timestamp
        moved = false
        let p = location(t)
        draggedBall = controller.movableBall(at: p)
        lastAngle = angle(of: p)
    }

    private func angle(of p: Vec) -> Double {
        guard let cue = controller.world.ball(controller.cueBall)?.pos else { return 0 }
        return (p - cue).angle
    }

    private func activeTouches(_ event: UIEvent?) -> [UITouch] {
        (event?.allTouches ?? []).filter { $0.phase != .ended && $0.phase != .cancelled && $0.view === view }
            .sorted { $0.timestamp < $1.timestamp }
    }

    override func touchesMoved(_ touches: Set<UITouch>, with event: UIEvent?) {
        if let start = pinch {
            let all = activeTouches(event)
            guard all.count >= 2 else { return }
            let a = all[0].location(in: view), b = all[1].location(in: view)
            let distance = max(20, hypot(a.x - b.x, a.y - b.y))
            let centre = CGPoint(x: (a.x + b.x) / 2, y: (a.y + b.y) / 2)
            eye.setScale(start.scale * start.distance / distance)
            eye.position = CGPoint(x: start.position.x - (centre.x - start.centre.x) * eye.xScale, y: start.position.y + (centre.y - start.centre.y) * eye.yScale)
            clampCamera()
            return
        }
        guard let t = aiming, touches.contains(t) else { return }
        let now = t.location(in: view)
        if !moved && hypot(now.x - touchStart.x, now.y - touchStart.y) > 6 {
            moved = true
            lastAngle = angle(of: location(t))
        }
        guard moved else { return }
        let p = location(t)
        if let id = draggedBall {
            let ok = controller.isAllowed(id, at: p)
            controller.move(id, to: p)
            // Green where the white may rest, red where it may not.
            ring(handRing, at: pt(p), radius: CGFloat(controller.world.radius) * unit * 2.1, color: ok ? UIColor(hex: 0x7CD992) : UIColor(hex: 0xEF4444), width: 2.5)
            return
        }
        guard let cue = controller.world.ball(controller.cueBall)?.pos else { return }
        let a = angle(of: p)
        // Right on top of the white the angle jumps: ignore it there.
        if p.distance(to: cue) > controller.world.radius * 1.6 {
            controller.turnAim(by: Angle.wrap(a - lastAngle) * style.sensitivity)
        }
        lastAngle = a
    }

    override func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent?) {
        if pinch != nil {
            if activeTouches(event).count < 2 { pinch = nil }
            return
        }
        guard let t = aiming, touches.contains(t) else { return }
        aiming = nil
        if draggedBall != nil {
            draggedBall = nil
            if moved { SoundEngine.shared.play(.tick) }
            if moved { return }
        }
        guard !moved, t.timestamp - touchTime < 0.4 else { return }
        let here = t.location(in: view)
        if let last = lastTap, t.timestamp - last.time < 0.32, hypot(here.x - last.point.x, here.y - last.point.y) < 40 {
            lastTap = nil
            resetCamera()
            return
        }
        lastTap = (t.timestamp, here)
        controller.tap(location(t))
    }

    override func touchesCancelled(_ touches: Set<UITouch>, with event: UIEvent?) {
        aiming = nil
        draggedBall = nil
        if activeTouches(event).count < 2 { pinch = nil }
    }
}

private func + (a: CGPoint, b: CGPoint) -> CGPoint { CGPoint(x: a.x + b.x, y: a.y + b.y) }
private func - (a: CGPoint, b: CGPoint) -> CGPoint { CGPoint(x: a.x - b.x, y: a.y - b.y) }
private func * (a: CGPoint, k: CGFloat) -> CGPoint { CGPoint(x: a.x * k, y: a.y * k) }

private extension SKShapeNode {
    /// Radius of the ring already drawn, so that the path is only made again when it changes.
    var userRadius: CGFloat {
        get { (userData?["radius"] as? CGFloat) ?? 0 }
        set {
            if userData == nil { userData = [:] }
            userData?["radius"] = newValue
        }
    }
}
