// MIT License
// Copyright (c) 2025 Sinan Nergiz — Lokus

import ARKit
import SceneKit
import SwiftUI

/// Parsel alanını AR düzlem üzerinde kare olarak önizler.
struct ARParcelPreviewView: View {
    let landAreaM2: Double
    var parcelLabel: String?

    private var sideMeters: Float {
        Float(sqrt(max(landAreaM2, 1)))
    }

    var body: some View {
        ZStack(alignment: .bottom) {
            ARParcelSceneView(sideMeters: sideMeters, label: parcelLabel)
                .ignoresSafeArea()

            VStack(spacing: 6) {
                if let parcelLabel {
                    Text(parcelLabel)
                        .font(.caption.bold())
                }
                Text("\(Int(landAreaM2).formatted()) m² · ~\(String(format: "%.0f", Double(sideMeters))) m kenar")
                    .font(.caption2)
                Text("Telefonu yatay bir yüzeye tutun")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
            .padding()
            .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 12))
            .padding()
        }
        .navigationTitle("AR Parsel Önizleme")
        .navigationBarTitleDisplayMode(.inline)
    }
}

private struct ARParcelSceneView: UIViewRepresentable {
    let sideMeters: Float
    let label: String?

    func makeUIView(context: Context) -> ARSCNView {
        let view = ARSCNView(frame: .zero)
        view.autoenablesDefaultLighting = true
        view.session.delegate = context.coordinator

        let config = ARWorldTrackingConfiguration()
        config.planeDetection = [.horizontal]
        view.session.run(config)

        context.coordinator.sceneView = view
        context.coordinator.sideMeters = sideMeters
        context.coordinator.label = label
        return view
    }

    func updateUIView(_ uiView: ARSCNView, context: Context) {
        context.coordinator.sideMeters = sideMeters
        context.coordinator.label = label
    }

    func makeCoordinator() -> Coordinator {
        Coordinator()
    }

    final class Coordinator: NSObject, ARSessionDelegate {
        weak var sceneView: ARSCNView?
        var sideMeters: Float = 10
        var label: String?
        private var parcelNode: SCNNode?

        func session(_ session: ARSession, didAdd anchors: [ARAnchor]) {
            guard parcelNode == nil else { return }
            for anchor in anchors {
                guard let planeAnchor = anchor as? ARPlaneAnchor, planeAnchor.alignment == .horizontal else { continue }
                placeParcel(on: planeAnchor)
                break
            }
        }

        private func placeParcel(on anchor: ARPlaneAnchor) {
            guard let sceneView else { return }

            let plane = SCNPlane(width: CGFloat(sideMeters), height: CGFloat(sideMeters))
            plane.firstMaterial?.diffuse.contents = UIColor(Color("AccentOrange")).withAlphaComponent(0.35)
            plane.firstMaterial?.isDoubleSided = true

            let node = SCNNode(geometry: plane)
            node.eulerAngles.x = -.pi / 2
            node.position = SCNVector3(anchor.center.x, anchor.center.y, anchor.center.z)

            if let label {
                let text = SCNText(string: label, extrusionDepth: 0.01)
                text.font = UIFont.systemFont(ofSize: 0.08, weight: .bold)
                text.firstMaterial?.diffuse.contents = UIColor.label
                let textNode = SCNNode(geometry: text)
                textNode.scale = SCNVector3(0.5, 0.5, 0.5)
                textNode.position = SCNVector3(-Float(sideMeters) / 4, 0.02, 0)
                node.addChildNode(textNode)
            }

            let anchorNode = SCNNode()
            anchorNode.transform = SCNMatrix4(anchor.transform)
            anchorNode.addChildNode(node)
            sceneView.scene.rootNode.addChildNode(anchorNode)
            parcelNode = anchorNode
        }
    }
}
