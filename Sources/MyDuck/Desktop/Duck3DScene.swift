import AppKit
import DuckKit
import SceneKit

/// Builds and animates a real-time 3D white duck model in SceneKit driven by `DuckRenderState`.
/// Styled after the chubby white Shuba duck (smooth pear-shaped silhouette, golden bill, bold
/// round black eyes, and chunky orange webbed feet) with full 3D lighting, shadows, and bones.
@MainActor
final class Duck3DScene {
    static let canvasUnits = CGSize(width: 156, height: 152)
    static let groundAnchor = CGPoint(x: 78, y: 22)
    static let halfWidthUnits: CGFloat = 42
    static let heightUnits: CGFloat = 90

    /// Category bitmask for duck body meshes (used for hit testing, excluding the shadow floor).
    static let duckMeshCategory = 1 << 0
    static let floorCategory = 1 << 1

    let scene = SCNScene()
    let cameraNode = SCNNode()

    private let depthRoot = SCNNode()
    private let yawRoot = SCNNode()
    private let tumblePivot = SCNNode()
    private let hipNode = SCNNode()
    private let bodyNode = SCNNode()
    private let tailNode = SCNNode()
    private let headPivot = SCNNode()
    private let lowerBillPivot = SCNNode()
    private let leftEyeNode = SCNNode()
    private let rightEyeNode = SCNNode()
    private let leftClosedEye = SCNNode()
    private let rightClosedEye = SCNNode()
    private let leftHappyEye = SCNNode()
    private let rightHappyEye = SCNNode()
    private let nearWingPivot = SCNNode()
    private let farWingPivot = SCNNode()
    private let nearLegPivot = SCNNode()
    private let farLegPivot = SCNNode()
    private let nearFootPivot = SCNNode()
    private let farFootPivot = SCNNode()
    private let sleepZNodes: [SCNNode]

    // Calibrated so y=0 (bottom of webbed feet) projects onto groundAnchor.y=22 out of 152.
    private static let unitScale: CGFloat = 0.01075
    private static let bodyCenterY: CGFloat = 0.44

    init() {
        scene.background.contents = NSColor.clear

        // Perspective camera framed so y=0 sits cleanly at groundAnchor.y with room to jump/tumble.
        let camera = SCNCamera()
        camera.fieldOfView = 30
        camera.zNear = 0.1
        camera.zFar = 20
        cameraNode.camera = camera
        cameraNode.position = SCNVector3(0, 0.58, 3.05)
        cameraNode.eulerAngles = SCNVector3(0, 0, 0)
        scene.rootNode.addChildNode(cameraNode)

        // Bright, clean 3-point lighting so white feathers read crisp & snowy with soft 3D volume.
        let keyLight = SCNLight()
        keyLight.type = .directional
        keyLight.color = NSColor(calibratedRed: 1.0, green: 0.99, blue: 0.97, alpha: 1.0)
        keyLight.intensity = 900
        keyLight.castsShadow = true
        keyLight.shadowColor = NSColor.black.withAlphaComponent(0.20)
        keyLight.shadowRadius = 6.0
        keyLight.shadowSampleCount = 12
        keyLight.shadowMode = .forward
        keyLight.orthographicScale = 1.6
        let keyNode = SCNNode()
        keyNode.light = keyLight
        keyNode.position = SCNVector3(-1.1, 2.8, 2.3)
        keyNode.look(at: SCNVector3(0, 0.38, 0))
        scene.rootNode.addChildNode(keyNode)

        let fillLight = SCNLight()
        fillLight.type = .directional
        fillLight.color = NSColor(calibratedRed: 0.94, green: 0.97, blue: 1.0, alpha: 1.0)
        fillLight.intensity = 520
        let fillNode = SCNNode()
        fillNode.light = fillLight
        fillNode.position = SCNVector3(2.0, 1.5, 1.8)
        fillNode.look(at: SCNVector3(0, 0.4, 0))
        scene.rootNode.addChildNode(fillNode)

        let rimLight = SCNLight()
        rimLight.type = .directional
        rimLight.color = NSColor.white
        rimLight.intensity = 340
        let rimNode = SCNNode()
        rimNode.light = rimLight
        rimNode.position = SCNVector3(0.0, 1.9, -2.5)
        rimNode.look(at: SCNVector3(0, 0.45, 0))
        scene.rootNode.addChildNode(rimNode)

        let ambient = SCNLight()
        ambient.type = .ambient
        ambient.color = NSColor(calibratedRed: 0.86, green: 0.88, blue: 0.92, alpha: 1.0)
        ambient.intensity = 660
        let ambientNode = SCNNode()
        ambientNode.light = ambient
        scene.rootNode.addChildNode(ambientNode)

        // Shadow-only transparent floor plane.
        let floorGeo = SCNPlane(width: 4.0, height: 4.0)
        let floorMat = SCNMaterial()
        floorMat.lightingModel = .shadowOnly
        floorMat.writesToDepthBuffer = false
        floorGeo.materials = [floorMat]
        let floorNode = SCNNode(geometry: floorGeo)
        floorNode.eulerAngles.x = -.pi / 2
        floorNode.position = SCNVector3(0, 0, 0)
        floorNode.categoryBitMask = Self.floorCategory
        scene.rootNode.addChildNode(floorNode)

        // Assemble hierarchical rig (feet touch y = 0 at rest).
        scene.rootNode.addChildNode(depthRoot)
        depthRoot.addChildNode(yawRoot)
        yawRoot.addChildNode(tumblePivot)
        tumblePivot.position = SCNVector3(0, Self.bodyCenterY, 0)
        tumblePivot.addChildNode(hipNode)
        hipNode.position = SCNVector3(0, -Self.bodyCenterY + 0.28, 0)

        hipNode.addChildNode(bodyNode)
        hipNode.addChildNode(nearLegPivot)
        hipNode.addChildNode(farLegPivot)

        // Materials matching the snowy white Shuba duck palette.
        let featherMat = Self.makeMaterial(color: NSColor(calibratedRed: 0.995, green: 0.995, blue: 1.0, alpha: 1), roughness: 0.78)
        let wingMat = Self.makeMaterial(color: NSColor(calibratedRed: 0.96, green: 0.97, blue: 0.985, alpha: 1), roughness: 0.80)
        let billMat = Self.makeMaterial(color: NSColor(calibratedRed: 1.0, green: 0.80, blue: 0.10, alpha: 1), roughness: 0.34)
        let lowerBillMat = Self.makeMaterial(color: NSColor(calibratedRed: 0.88, green: 0.68, blue: 0.06, alpha: 1), roughness: 0.38)
        let mouthMat = Self.makeMaterial(color: NSColor(calibratedRed: 0.86, green: 0.25, blue: 0.22, alpha: 1), roughness: 0.6)
        let footMat = Self.makeMaterial(color: NSColor(calibratedRed: 1.0, green: 0.43, blue: 0.02, alpha: 1), roughness: 0.40)
        let eyeMat = Self.makeMaterial(color: NSColor(calibratedRed: 0.05, green: 0.05, blue: 0.07, alpha: 1), roughness: 0.12)
        let highlightMat = SCNMaterial()
        highlightMat.diffuse.contents = NSColor.white
        highlightMat.emission.contents = NSColor.white
        let darkLineMat = Self.makeMaterial(color: NSColor(calibratedRed: 0.10, green: 0.10, blue: 0.12, alpha: 1), roughness: 0.5)

        // Plump chubby white duck torso (facing +X)
        let torsoGeo = SCNSphere(radius: 0.225)
        torsoGeo.segmentCount = 32
        torsoGeo.materials = [featherMat]
        let torsoNode = Self.meshNode(torsoGeo)
        torsoNode.position = SCNVector3(-0.02, 0.085, 0)
        torsoNode.scale = SCNVector3(1.12, 0.96, 0.98)
        bodyNode.addChildNode(torsoNode)

        // Round breast puff forward
        let chestGeo = SCNSphere(radius: 0.175)
        chestGeo.segmentCount = 24
        chestGeo.materials = [featherMat]
        let chestNode = Self.meshNode(chestGeo)
        chestNode.position = SCNVector3(0.08, 0.135, 0)
        chestNode.scale = SCNVector3(0.96, 1.08, 0.92)
        bodyNode.addChildNode(chestNode)

        // Cute upturned tail at -X (resembles Shuba duck's swooping tail feather)
        let tailGeo = SCNCone(topRadius: 0.014, bottomRadius: 0.105, height: 0.19)
        tailGeo.radialSegmentCount = 20
        tailGeo.materials = [featherMat]
        let tailMesh = Self.meshNode(tailGeo)
        tailMesh.position = SCNVector3(-0.055, 0.045, 0)
        tailMesh.eulerAngles.z = 0.95
        tailNode.position = SCNVector3(-0.185, 0.15, 0)
        tailNode.addChildNode(tailMesh)
        bodyNode.addChildNode(tailNode)

        // Smooth thick chubby neck seamlessly blending torso into the smooth round Shuba head
        let neckGeo = SCNSphere(radius: 0.165)
        neckGeo.segmentCount = 32
        neckGeo.materials = [featherMat]
        let neckMesh = Self.meshNode(neckGeo)
        neckMesh.position = SCNVector3(0.065, 0.275, 0)
        neckMesh.scale = SCNVector3(0.95, 1.42, 0.94)
        neckMesh.eulerAngles.z = -0.10
        bodyNode.addChildNode(neckMesh)

        // Wings (+Z near, -Z far)
        bodyNode.addChildNode(nearWingPivot)
        bodyNode.addChildNode(farWingPivot)
        nearWingPivot.position = SCNVector3(0.01, 0.155, 0.185)
        farWingPivot.position = SCNVector3(0.01, 0.155, -0.185)

        let buildWing: (CGFloat) -> SCNNode = { side in
            let wingGeo = SCNSphere(radius: 0.135)
            wingGeo.segmentCount = 24
            wingGeo.materials = [wingMat]
            let wing = Self.meshNode(wingGeo)
            wing.position = SCNVector3(-0.075, -0.04, side * 0.018)
            wing.scale = SCNVector3(1.40, 0.80, 0.36)
            wing.eulerAngles = SCNVector3(side * 0.14, side * -0.18, 0.14)
            return wing
        }
        nearWingPivot.addChildNode(buildWing(1))
        farWingPivot.addChildNode(buildWing(-1))

        // Smooth rounded head (no spiky tuft — keeps the iconic smooth white Shuba head!)
        headPivot.position = SCNVector3(0.085, 0.44, 0)
        bodyNode.addChildNode(headPivot)

        let headGeo = SCNSphere(radius: 0.168)
        headGeo.segmentCount = 32
        headGeo.materials = [featherMat]
        let headMesh = Self.meshNode(headGeo)
        headMesh.position = SCNVector3(0, 0.025, 0)
        headMesh.scale = SCNVector3(0.98, 1.07, 0.98)
        headPivot.addChildNode(headMesh)

        // Iconic round black Shuba eyes with tiny specular gleam
        let buildEye: (CGFloat) -> (open: SCNNode, closed: SCNNode, happy: SCNNode) = { side in
            let eyeGroup = SCNNode()
            eyeGroup.position = SCNVector3(0.118, 0.078, side * 0.082)

            let ballGeo = SCNSphere(radius: 0.031)
            ballGeo.segmentCount = 16
            ballGeo.materials = [eyeMat]
            let ball = Self.meshNode(ballGeo)
            ball.scale = SCNVector3(0.82, 1.04, 0.86)
            eyeGroup.addChildNode(ball)

            let specGeo = SCNSphere(radius: 0.0075)
            specGeo.materials = [highlightMat]
            let spec = Self.meshNode(specGeo)
            spec.position = SCNVector3(0.017, 0.012, side * 0.010)
            eyeGroup.addChildNode(spec)

            // Closed eyelid arc sitting just proud of the head surface.
            let lidGeo = SCNCapsule(capRadius: 0.0075, height: 0.054)
            lidGeo.materials = [darkLineMat]
            let closed = Self.meshNode(lidGeo)
            closed.position = SCNVector3(0.130, 0.078, side * 0.092)
            closed.eulerAngles = SCNVector3(0, side * -0.45, .pi / 2)

            // Happy "^" eye
            let happyNode = SCNNode()
            happyNode.position = SCNVector3(0.130, 0.078, side * 0.092)
            let segGeo = SCNCapsule(capRadius: 0.0065, height: 0.034)
            segGeo.materials = [darkLineMat]
            let segA = Self.meshNode(segGeo)
            segA.position = SCNVector3(0.009, 0.007, 0)
            segA.eulerAngles = SCNVector3(0, 0, -0.72)
            let segB = Self.meshNode(segGeo)
            segB.position = SCNVector3(-0.009, 0.007, 0)
            segB.eulerAngles = SCNVector3(0, 0, 0.72)
            happyNode.addChildNode(segA)
            happyNode.addChildNode(segB)
            happyNode.eulerAngles.y = side * -0.45

            return (eyeGroup, closed, happyNode)
        }

        let leftE = buildEye(1)
        leftEyeNode.addChildNode(leftE.open)
        leftClosedEye.addChildNode(leftE.closed)
        leftHappyEye.addChildNode(leftE.happy)
        headPivot.addChildNode(leftEyeNode)
        headPivot.addChildNode(leftClosedEye)
        headPivot.addChildNode(leftHappyEye)

        let rightE = buildEye(-1)
        rightEyeNode.addChildNode(rightE.open)
        rightClosedEye.addChildNode(rightE.closed)
        rightHappyEye.addChildNode(rightE.happy)
        headPivot.addChildNode(rightEyeNode)
        headPivot.addChildNode(rightClosedEye)
        headPivot.addChildNode(rightHappyEye)

        // Broad golden-yellow Shuba bill
        let upperBillGeo = SCNSphere(radius: 0.094)
        upperBillGeo.segmentCount = 24
        upperBillGeo.materials = [billMat]
        let upperBill = Self.meshNode(upperBillGeo)
        upperBill.position = SCNVector3(0.175, 0.016, 0)
        upperBill.scale = SCNVector3(1.06, 0.40, 1.12)
        upperBill.eulerAngles.z = -0.04
        headPivot.addChildNode(upperBill)

        lowerBillPivot.position = SCNVector3(0.115, -0.006, 0)
        headPivot.addChildNode(lowerBillPivot)

        let lowerBillGeo = SCNSphere(radius: 0.086)
        lowerBillGeo.segmentCount = 20
        lowerBillGeo.materials = [lowerBillMat]
        let lowerBill = Self.meshNode(lowerBillGeo)
        lowerBill.position = SCNVector3(0.055, -0.012, 0)
        lowerBill.scale = SCNVector3(0.98, 0.34, 0.98)
        lowerBillPivot.addChildNode(lowerBill)

        let mouthGeo = SCNSphere(radius: 0.062)
        mouthGeo.materials = [mouthMat]
        let mouthMesh = Self.meshNode(mouthGeo)
        mouthMesh.position = SCNVector3(0.048, 0.0, 0)
        mouthMesh.scale = SCNVector3(0.88, 0.28, 0.80)
        lowerBillPivot.addChildNode(mouthMesh)

        // Chunkier, bigger orange legs & wide webbed paddle feet (+Z near, -Z far)
        nearLegPivot.position = SCNVector3(0.0, -0.03, 0.098)
        farLegPivot.position = SCNVector3(0.0, -0.03, -0.098)

        let setupLeg: (SCNNode, SCNNode) -> Void = { legPivot, footPivot in
            let shinGeo = SCNCapsule(capRadius: 0.032, height: 0.24)
            shinGeo.radialSegmentCount = 16
            shinGeo.materials = [footMat]
            let shin = Self.meshNode(shinGeo)
            shin.position = SCNVector3(0, -0.11, 0)
            legPivot.addChildNode(shin)

            footPivot.position = SCNVector3(0, -0.228, 0)
            legPivot.addChildNode(footPivot)

            // Big broad orange webbed paddle foot!
            let webGeo = SCNCylinder(radius: 0.095, height: 0.028)
            webGeo.radialSegmentCount = 18
            webGeo.materials = [footMat]
            let web = Self.meshNode(webGeo)
            web.position = SCNVector3(0.055, 0, 0)
            web.scale = SCNVector3(1.12, 1.0, 0.92)
            footPivot.addChildNode(web)

            // Three rounded webbed toes extending forward (+X)
            let toeGeo = SCNCapsule(capRadius: 0.022, height: 0.14)
            toeGeo.materials = [footMat]
            for angle: CGFloat in [-0.36, 0, 0.36] {
                let toe = Self.meshNode(toeGeo)
                toe.eulerAngles = SCNVector3(0, angle, .pi / 2)
                toe.position = SCNVector3(0.072, 0.002, -sin(angle) * 0.045)
                footPivot.addChildNode(toe)
            }
        }
        setupLeg(nearLegPivot, nearFootPivot)
        setupLeg(farLegPivot, farFootPivot)

        // Floating 3D sleep "Z" nodes (16pt text scaled down so strokes stay crisp).
        var zs: [SCNNode] = []
        let zMat = SCNMaterial()
        zMat.isDoubleSided = true
        zMat.diffuse.contents = NSColor(calibratedRed: 0.28, green: 0.36, blue: 0.56, alpha: 1)
        zMat.emission.contents = NSColor(calibratedRed: 0.22, green: 0.30, blue: 0.48, alpha: 1)
        for _ in 0..<3 {
            let textGeo = SCNText(string: "z", extrusionDepth: 1.5)
            textGeo.font = NSFont.systemFont(ofSize: 16, weight: .heavy)
            textGeo.flatness = 0.2
            textGeo.materials = [zMat]
            let zNode = SCNNode(geometry: textGeo)
            zNode.isHidden = true
            zNode.categoryBitMask = Self.floorCategory
            scene.rootNode.addChildNode(zNode)
            zs.append(zNode)
        }
        self.sleepZNodes = zs
    }

    private static func makeMaterial(color: NSColor, roughness: CGFloat) -> SCNMaterial {
        let m = SCNMaterial()
        m.lightingModel = .physicallyBased
        m.diffuse.contents = color
        m.roughness.contents = roughness
        m.metalness.contents = 0.02
        return m
    }

    private static func meshNode(_ geometry: SCNGeometry) -> SCNNode {
        let node = SCNNode(geometry: geometry)
        node.categoryBitMask = duckMeshCategory
        node.castsShadow = true
        return node
    }

    /// Updates all 3D bones, facial expressions, shadow depth, and sleep Z's from `DuckRenderState`.
    func apply(state: DuckRenderState, depthScale: CGFloat = 1.0) {
        let pose = state.pose
        let s = Self.unitScale
        let ds = depthScale
        depthRoot.scale = SCNVector3(ds, ds, ds)

        // Smooth 3D turn facing (+1 right angled 10° toward camera ... -1 left angled 10° toward camera).
        let f = clamp(state.facing, -1, 1)
        let u = (1 - f) / 2 // 0 when +1 (right), 1 when -1 (left)
        let yawAngle = -lerp(0.18, .pi - 0.18, u)
        yawRoot.eulerAngles.y = yawAngle
        yawRoot.position = SCNVector3(pose.shiftX * s, pose.lift * s, 0)

        // Tumble around body center during throws / flips.
        tumblePivot.eulerAngles.z = pose.rotation * (f < 0 ? -1 : 1)
        tumblePivot.eulerAngles.x = abs(pose.rotation) > 0.05 ? sin(pose.rotation * 0.7) * 0.25 : 0

        // Squash & stretch and hip drop/bob.
        let sx = 1 + 0.22 * pose.squash
        let sy = 1 - 0.22 * pose.squash
        hipNode.scale = SCNVector3(sx, sy, sx)
        let crouchDrop = 0.095 * pose.crouch
        hipNode.position.y = -Self.bodyCenterY + 0.28 + (pose.bob - crouchDrop * 86) * s * 0.65

        // Body forward lean & waddle roll.
        bodyNode.eulerAngles.z = -pose.bodyTilt
        bodyNode.eulerAngles.x = pose.tailWag * 0.22

        // Tail wag.
        tailNode.eulerAngles.z = pose.tailWag * 0.45

        // 3D Head turns, pitch, and neck offset.
        headPivot.position = SCNVector3(
            0.085 + pose.neck.x * s * 0.8,
            0.44 + pose.neck.y * s * 0.8,
            0
        )
        headPivot.eulerAngles.z = -pose.headTilt
        // Head yaw turns toward the viewer (+Z) regardless of whether duck faces right or left.
        headPivot.eulerAngles.y = (f >= 0 ? -1 : 1) * pose.headYaw * 1.15
        headPivot.eulerAngles.x = pose.headTilt * 0.22

        // Mouth opening.
        lowerBillPivot.eulerAngles.z = -clamp01(pose.beakOpen) * 0.48

        // Eyes (open / blinking / happy).
        let isHappy = pose.happyEyes > 0.5
        let isClosed = !isHappy && pose.eyeOpen < 0.22
        let eyeOpenScale = clamp(pose.eyeOpen, 0.15, 1)
        for (openNode, closedNode, happyNode) in [
            (leftEyeNode, leftClosedEye, leftHappyEye),
            (rightEyeNode, rightClosedEye, rightHappyEye),
        ] {
            openNode.isHidden = isHappy || isClosed
            closedNode.isHidden = !isClosed
            happyNode.isHidden = !isHappy
            openNode.scale = SCNVector3(1, eyeOpenScale, 1)
        }

        // Wings flap outward and upward.
        nearWingPivot.eulerAngles.z = pose.wingAngle * 0.85
        nearWingPivot.eulerAngles.x = -pose.wingAngle * 0.45
        farWingPivot.eulerAngles.z = pose.wingAngle * 0.85
        farWingPivot.eulerAngles.x = pose.wingAngle * 0.45

        // Bigger stride & leg tuck when sitting/sleeping.
        let tuck = pose.crouch
        let nearLift = pose.nearLeg.lift * s * 1.35
        let farLift = pose.farLeg.lift * s * 1.35
        let nearStride = pose.nearLeg.x * s * 1.35
        let farStride = pose.farLeg.x * s * 1.35

        nearLegPivot.position = SCNVector3(nearStride, -0.03 + nearLift + tuck * 0.14, 0.098)
        farLegPivot.position = SCNVector3(farStride, -0.03 + farLift + tuck * 0.14, -0.098)
        nearLegPivot.scale = SCNVector3(1, 1 - 0.5 * tuck, 1)
        farLegPivot.scale = SCNVector3(1, 1 - 0.5 * tuck, 1)
        nearLegPivot.eulerAngles.z = pose.nearLeg.x * 0.045 - tuck * 0.95
        farLegPivot.eulerAngles.z = pose.farLeg.x * 0.045 - tuck * 0.95
        nearFootPivot.eulerAngles.z = pose.nearLeg.toeAngle + tuck * 0.95
        farFootPivot.eulerAngles.z = pose.farLeg.toeAngle + tuck * 0.95

        // Floating 3D sleep Z's.
        for (i, zNode) in sleepZNodes.enumerated() {
            if pose.sleepiness <= 0.05 {
                zNode.isHidden = true
                continue
            }
            var p = (state.time * 0.4 + Double(i) / 3).truncatingRemainder(dividingBy: 1)
            if p < 0 { p += 1 }
            let t = CGFloat(p)
            let alpha = pose.sleepiness * sin(.pi * t)
            if alpha <= 0.02 {
                zNode.isHidden = true
                continue
            }
            zNode.isHidden = false
            let zScale = (0.0045 + 0.0055 * t) * depthScale
            zNode.scale = SCNVector3(zScale, zScale, zScale)
            let dirX: CGFloat = f < 0 ? -1 : 1
            zNode.position = SCNVector3(
                (0.16 + t * 0.16 + sin(t * 6) * 0.02) * dirX * depthScale,
                (0.72 + t * 0.28) * depthScale,
                0.10
            )
            zNode.opacity = alpha
        }
    }
}
