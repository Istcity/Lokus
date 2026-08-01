// MIT License
// Copyright (c) 2025 Sinan Nergiz — Lokus

import CoreLocation
import MapKit
import UIKit

/// Seçili konum için harita anlık görüntüsü (PDF paylaşımı).
enum MapSnapshotService {
    /// Standart harita + pin; başarısız olursa nil.
    static func snapshot(
        at coordinate: CLLocationCoordinate2D,
        size: CGSize = CGSize(width: 1200, height: 720),
        span: MKCoordinateSpan = MKCoordinateSpan(latitudeDelta: 0.012, longitudeDelta: 0.012)
    ) async -> UIImage? {
        let options = MKMapSnapshotter.Options()
        options.region = MKCoordinateRegion(center: coordinate, span: span)
        options.size = size
        options.scale = 2
        options.mapType = .standard
        options.showsBuildings = true
        options.pointOfInterestFilter = .includingAll

        let snapshotter = MKMapSnapshotter(options: options)
        do {
            let snapshot = try await snapshotter.start()
            return annotate(snapshot: snapshot, coordinate: coordinate)
        } catch {
            return nil
        }
    }

    private static func annotate(snapshot: MKMapSnapshotter.Snapshot, coordinate: CLLocationCoordinate2D) -> UIImage {
        let image = snapshot.image
        let format = UIGraphicsImageRendererFormat()
        format.scale = image.scale
        let renderer = UIGraphicsImageRenderer(size: image.size, format: format)

        return renderer.image { _ in
            image.draw(at: .zero)

            let point = snapshot.point(for: coordinate)
            let pinSize: CGFloat = 28
            let pinRect = CGRect(
                x: point.x - pinSize / 2,
                y: point.y - pinSize,
                width: pinSize,
                height: pinSize
            )

            let pinColor = UIColor(named: "AccentOrange") ?? .systemOrange
            let config = UIImage.SymbolConfiguration(pointSize: pinSize, weight: .bold)
            if let pin = UIImage(systemName: "mappin.circle.fill", withConfiguration: config)?
                .withTintColor(pinColor, renderingMode: .alwaysOriginal) {
                pin.draw(in: pinRect)
            } else {
                pinColor.setFill()
                UIBezierPath(ovalIn: CGRect(
                    x: point.x - 8,
                    y: point.y - 8,
                    width: 16,
                    height: 16
                )).fill()
            }
        }
    }
}
