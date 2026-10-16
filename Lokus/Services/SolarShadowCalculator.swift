// MIT License
// Copyright (c) 2025 Sinan Nergiz — Lokus
//
// NOAA (National Oceanic and Atmospheric Administration) Güneş Geometrisi Hesaplayıcısı.
// Tamamen cihaz içinde, yerel saat dilimi ve boylam ofsetine duyarlı astronomik hesaplama.

import CoreLocation
import Foundation

// MARK: - Mevsim Seçimi (Yaz ve Kış Analizi)

/// Güneş ve gölge analizi için astronomik mevsim referansları.
enum SolarSeason: String, CaseIterable, Identifiable, Codable {
    case summer = "Yaz"     // 21 Haziran (Yaz Dönencesi - En dik güneş, en kısa gölge)
    case winter = "Kış"     // 21 Aralık (Kış Dönencesi - En alçak güneş, en uzun gölge)
    case equinox = "Bahar"  // 21 Mart (Ekinoks - Varsayılan ortalama referans)

    var id: String { rawValue }

    var title: String {
        switch self {
        case .summer: "Yaz (21 Haz)"
        case .winter: "Kış (21 Ara)"
        case .equinox: "Bahar (Ekinoks)"
        }
    }

    var icon: String {
        switch self {
        case .summer: "sun.max.fill"
        case .winter: "snowflake"
        case .equinox: "leaf.fill"
        }
    }

    /// Verilen saat için ilgili mevsimin referans tarihini üretir.
    func targetDate(hour: Double) -> Date {
        let cal = Calendar.current
        var comps = DateComponents()
        comps.year = 2026
        switch self {
        case .summer:
            comps.month = 6
            comps.day = 21
        case .winter:
            comps.month = 12
            comps.day = 21
        case .equinox:
            comps.month = 3
            comps.day = 21
        }
        comps.hour = Int(hour)
        comps.minute = Int((hour.truncatingRemainder(dividingBy: 1)) * 60)
        comps.second = 0
        return cal.date(from: comps) ?? Date()
    }
}

enum SolarShadowCalculator {

    // MARK: - Public API

    struct SolarMetrics: Equatable {
        let azimuth: Double                     // Güneş azimutu (0-360°, Kuzey=0°, Doğu=90°, Güney=180°, Batı=270°)
        let elevation: Double                   // Astronomik ufuk açısı (0°-90°)
        let effectiveElevation: Double          // Yerşekilleri / topoğrafya açısına göre efektif geliş açısı
        let shadowLengthMeters: Double          // Haritada görselleştirilen 3D gölge uzunluğu (metre)
        let physicalShadowLengthMeters: Double  // Gerçek fiziksel gölge boyu (metre)
        let buildingHeightMeters: Double        // 3D Bina yüksekliği (metre)
        let terrainSlopeDegrees: Double         // Yamaç eğim açısı
        let terrainAspect: String               // "Güney Yamaç (Bol Işık)", "Kuzey Yamaç (Gölge)", "Düz Zemin"
        let cardinalDirection: String           // "Güney", "Güney-Batı" vb.
        let isDaylight: Bool                    // Gündüz / aktif güneş
        let season: SolarSeason                 // Mevsim referansı

        var shadowRatioText: String {
            String(format: "%.1f× Bina Boyu", shadowLengthMeters / max(buildingHeightMeters, 1.0))
        }

        var illuminationStatus: String {
            if effectiveElevation >= 55.0 {
                return "Tepe Güneşi · Minimum Gölge · Yüksek Işık"
            } else if effectiveElevation >= 30.0 {
                return "Açık Gün Işığı · Dengeli Gölge"
            } else if effectiveElevation >= 15.0 {
                return "Yatay Işık · Uzayan 3D Bina Gölgesi"
            } else {
                return "Alacakaranlık / Ufuk Hattı Gölgesi"
            }
        }
    }

    /// Yerşekilleri ve 3D bina yüksekliğini hesaba katan gelişmiş güneş & gölge metrikleri
    static func solarMetrics(
        at coordinate: CLLocationCoordinate2D,
        date: Date,
        season: SolarSeason = .equinox,
        referenceBuildingHeightMeters: Double = 16.0,
        terrainSlopeDegrees: Double = 0.0,
        terrainAspectDegrees: Double = 180.0
    ) -> SolarMetrics? {
        let (rawElevation, azimuth) = sunPosition(coordinate: coordinate, date: date)
        guard rawElevation > 0.5 else { return nil }

        // Yerşekli (Topoğrafya) etkisi:
        // Güneş yönü ile yamaç bakı yönü arasındaki açı farkı
        let angleDiff = abs(azimuth - terrainAspectDegrees)
        let slopeFactor = cos(angleDiff * .pi / 180.0) * sin(terrainSlopeDegrees * .pi / 180.0)
        let effectiveElevation = max(1.5, min(88.0, rawElevation + (slopeFactor * 180.0 / .pi)))

        // 3D Bina Yüksekliği (H) üzerinden fiziksel gölge boyu: L = H / tan(effectiveElevation)
        let elevRad = max(0.04, effectiveElevation * .pi / 180.0)
        let physicalShadowLength = referenceBuildingHeightMeters / tan(elevRad)

        // Harita görünürlüğü ve görsel netlik için ölçekli gölge uzunluğu (24m - 520m)
        let scaledShadowLength = max(24.0, min(physicalShadowLength * 5.2, 520.0))

        let cardinal = cardinalDirection(from: azimuth)
        let terrainLabel = terrainAspectLabel(aspectDegrees: terrainAspectDegrees, slopeDegrees: terrainSlopeDegrees)

        return SolarMetrics(
            azimuth: azimuth,
            elevation: rawElevation,
            effectiveElevation: effectiveElevation,
            shadowLengthMeters: scaledShadowLength,
            physicalShadowLengthMeters: physicalShadowLength,
            buildingHeightMeters: referenceBuildingHeightMeters,
            terrainSlopeDegrees: terrainSlopeDegrees,
            terrainAspect: terrainLabel,
            cardinalDirection: cardinal,
            isDaylight: true,
            season: season
        )
    }

    private static func terrainAspectLabel(aspectDegrees: Double, slopeDegrees: Double) -> String {
        guard slopeDegrees > 3.0 else { return "Düz Zemin / Plato" }
        let normalized = aspectDegrees.truncatingRemainder(dividingBy: 360.0)
        switch normalized {
        case 315.0...360.0, 0.0..<45.0: return "Kuzey Yamaç (Gölge Alan)"
        case 45.0..<135.0: return "Doğu Yamaç (Sabah Güneşi)"
        case 135.0..<225.0: return "Güney Yamaç (Bol Güneş Alan)"
        case 225.0..<315.0: return "Batı Yamaç (Öğleden Sonra Işığı)"
        default: return "Eğimli Zemin"
        }
    }

    /// 3D Bina prizmasından zemine vuran gerçekçi 3D gölge zarfı poligonu (Bina tabanı + çatı köşe izdüşümü)
    static func building3DShadowCone(
        origin: CLLocationCoordinate2D,
        azimuthDegrees: Double,
        lengthMeters: Double,
        buildingWidthMeters: Double = 20.0,
        buildingDepthMeters: Double = 16.0
    ) -> [CLLocationCoordinate2D] {
        let shadowBearing = (azimuthDegrees + 180.0).truncatingRemainder(dividingBy: 360.0)

        // 1. Bina Ön Taban Köşeleri
        let frontLeft = destination(from: origin, bearing: (shadowBearing - 90).truncatingRemainder(dividingBy: 360), distance: buildingWidthMeters / 2.0)
        let frontRight = destination(from: origin, bearing: (shadowBearing + 90).truncatingRemainder(dividingBy: 360), distance: buildingWidthMeters / 2.0)

        // 2. Bina Arka Taban Köşeleri
        let backCenter = destination(from: origin, bearing: shadowBearing, distance: buildingDepthMeters)
        let backLeft = destination(from: backCenter, bearing: (shadowBearing - 90).truncatingRemainder(dividingBy: 360), distance: buildingWidthMeters / 2.0)
        let backRight = destination(from: backCenter, bearing: (shadowBearing + 90).truncatingRemainder(dividingBy: 360), distance: buildingWidthMeters / 2.0)

        // 3. Çatı ve Tepe İzdüşümü (Gölge Ucu)
        let tipCenter = destination(from: origin, bearing: shadowBearing, distance: lengthMeters)
        let tipWidth = buildingWidthMeters * 1.35
        let tipLeft = destination(from: tipCenter, bearing: (shadowBearing - 90).truncatingRemainder(dividingBy: 360), distance: tipWidth / 2.0)
        let tipRight = destination(from: tipCenter, bearing: (shadowBearing + 90).truncatingRemainder(dividingBy: 360), distance: tipWidth / 2.0)

        return [frontLeft, frontRight, backRight, tipRight, tipLeft, backLeft]
    }

    /// Gerçekçi zemin gölge alanı poligonu (karanlık umbra & penumbra konisi).
    static func shadowCone(
        origin: CLLocationCoordinate2D,
        azimuthDegrees: Double,
        lengthMeters: Double,
        baseWidthMeters: Double = 22.0
    ) -> [CLLocationCoordinate2D] {
        building3DShadowCone(
            origin: origin,
            azimuthDegrees: azimuthDegrees,
            lengthMeters: lengthMeters,
            buildingWidthMeters: baseWidthMeters,
            buildingDepthMeters: baseWidthMeters * 0.8
        )
    }

    /// Gerçekçi yumuşak dış yarıgölge (Penumbra) difüzyon poligonu.
    static func softPenumbraCone(
        origin: CLLocationCoordinate2D,
        azimuthDegrees: Double,
        lengthMeters: Double,
        baseWidthMeters: Double = 30.0
    ) -> [CLLocationCoordinate2D] {
        let shadowBearing = (azimuthDegrees + 180.0).truncatingRemainder(dividingBy: 360.0)
        let originLeft = destination(from: origin, bearing: (shadowBearing - 90).truncatingRemainder(dividingBy: 360), distance: baseWidthMeters / 2.0)
        let originRight = destination(from: origin, bearing: (shadowBearing + 90).truncatingRemainder(dividingBy: 360), distance: baseWidthMeters / 2.0)

        let endCenter = destination(from: origin, bearing: shadowBearing, distance: lengthMeters * 1.1)
        let endWidth = baseWidthMeters * 1.8
        let endLeft = destination(from: endCenter, bearing: (shadowBearing - 90).truncatingRemainder(dividingBy: 360), distance: endWidth / 2.0)
        let endRight = destination(from: endCenter, bearing: (shadowBearing + 90).truncatingRemainder(dividingBy: 360), distance: endWidth / 2.0)

        return [originLeft, originRight, endRight, endLeft]
    }

    /// Güneşten parsele doğru açılan yumuşak güneş ışığı aydınlatma konisi.
    static func illuminationCone(
        sunPosition: CLLocationCoordinate2D,
        target: CLLocationCoordinate2D,
        beamWidthMeters: Double = 36.0
    ) -> [CLLocationCoordinate2D] {
        let azimuth = bearing(from: sunPosition, to: target)
        let leftBase = destination(from: target, bearing: (azimuth - 90).truncatingRemainder(dividingBy: 360), distance: beamWidthMeters / 2.0)
        let rightBase = destination(from: target, bearing: (azimuth + 90).truncatingRemainder(dividingBy: 360), distance: beamWidthMeters / 2.0)
        return [sunPosition, rightBase, leftBase]
    }

    /// Verilen tarih/saat ve koordinat için güneş azimut açısını derece cinsinden hesaplar.
    static func solarAzimuth(
        at coordinate: CLLocationCoordinate2D,
        date: Date
    ) -> Double? {
        let (elevation, azimuth) = sunPosition(coordinate: coordinate, date: date)
        guard elevation > 0.5 else { return nil }
        return azimuth
    }

    /// Gölge çizgisinin uç noktasını hesaplar.
    static func shadowEndPoint(
        origin: CLLocationCoordinate2D,
        azimuthDegrees: Double,
        lengthMeters: Double = 200
    ) -> CLLocationCoordinate2D {
        let shadowBearing = (azimuthDegrees + 180.0).truncatingRemainder(dividingBy: 360.0)
        return destination(from: origin, bearing: shadowBearing, distance: lengthMeters)
    }

    /// Güneş ışığının geldiği yönün pusula karşılığı.
    static func cardinalDirection(from azimuth: Double) -> String {
        let normalized = azimuth.truncatingRemainder(dividingBy: 360.0)
        switch normalized {
        case 337.5...360.0, 0.0..<22.5: return "Kuzey"
        case 22.5..<67.5: return "Kuzey-Doğu"
        case 67.5..<112.5: return "Doğu"
        case 112.5..<157.5: return "Güney-Doğu"
        case 157.5..<202.5: return "Güney"
        case 202.5..<247.5: return "Güney-Batı"
        case 247.5..<292.5: return "Batı"
        case 292.5..<337.5: return "Kuzey-Batı"
        default: return "Güney"
        }
    }

    /// İki nokta arasındaki yön açısını (bearing) hesaplar.
    static func bearing(from start: CLLocationCoordinate2D, to end: CLLocationCoordinate2D) -> Double {
        let lat1 = start.latitude * .pi / 180
        let lon1 = start.longitude * .pi / 180
        let lat2 = end.latitude * .pi / 180
        let lon2 = end.longitude * .pi / 180

        let dLon = lon2 - lon1
        let y = sin(dLon) * cos(lat2)
        let x = cos(lat1) * sin(lat2) - sin(lat1) * cos(lat2) * cos(dLon)
        let radians = atan2(y, x)
        let degrees = radians * 180 / .pi
        return (degrees + 360).truncatingRemainder(dividingBy: 360)
    }

    // MARK: - NOAA Astronomik Güneş Pozisyonu Algoritması

    /// NOAA Standart Denklemleri ile hassas (elevation, azimuth) hesaplar.
    private static func sunPosition(
        coordinate: CLLocationCoordinate2D,
        date: Date
    ) -> (elevation: Double, azimuth: Double) {
        let lat = coordinate.latitude
        let lon = coordinate.longitude

        // 1. Julian Günü ve Yüzyılı
        let jd = julianDay(from: date)
        let t = (jd - 2_451_545.0) / 36525.0

        // 2. Geometrik Ortalama Boylam ve Anomali
        let l0 = (280.46646 + t * (36000.76983 + t * 0.0003032)).truncatingRemainder(dividingBy: 360.0)
        let m = (357.52911 + t * (35999.05029 - 0.0001537 * t)).truncatingRemainder(dividingBy: 360.0)
        let mRad = m * .pi / 180.0
        let e = 0.016708634 - t * (0.000042037 + 0.0000001267 * t)

        // Güneş merkez denklemi
        let c = sin(mRad) * (1.914602 - t * (0.004817 + 0.000014 * t))
            + sin(2 * mRad) * (0.019993 - 0.000101 * t)
            + sin(3 * mRad) * 0.000289

        let trueLong = l0 + c
        let apparentLong = trueLong - 0.00569 - 0.00478 * sin((125.04 - 1934.136 * t) * .pi / 180.0)
        let apparentLongRad = apparentLong * .pi / 180.0

        // Ortalama ekliptik eğim
        let obliq0 = 23.0 + (26.0 + (21.448 - t * (46.815 + t * (0.00059 - t * 0.001813))) / 60.0) / 60.0
        let obliq = obliq0 + 0.00256 * cos((125.04 - 1934.136 * t) * .pi / 180.0)
        let obliqRad = obliq * .pi / 180.0

        // Güneş sapması (declination)
        let sinDec = sin(obliqRad) * sin(apparentLongRad)
        let decl = asin(sinDec) // radyan

        // Zaman Denklemi (Equation of Time - dakika)
        let y = tan(obliqRad / 2.0) * tan(obliqRad / 2.0)
        let l0Rad = l0 * .pi / 180.0
        let eot = 4.0 * (180.0 / .pi) * (
            y * sin(2.0 * l0Rad)
            - 2.0 * e * sin(mRad)
            + 4.0 * e * y * sin(mRad) * cos(2.0 * l0Rad)
            - 0.5 * y * y * sin(4.0 * l0Rad)
            - 1.25 * e * e * sin(2.0 * mRad)
        )

        // 3. Yerel Saat Dilimi ve Gerçek Güneş Zamanı
        let cal = Calendar.current
        let comps = cal.dateComponents([.hour, .minute, .second], from: date)
        let localMinutes = Double(comps.hour ?? 12) * 60.0 + Double(comps.minute ?? 0) + Double(comps.second ?? 0) / 60.0
        let tzOffsetMinutes = Double(cal.timeZone.secondsFromGMT(for: date)) / 60.0

        // True Solar Time (TST in minutes)
        let timeOffset = eot + 4.0 * lon - tzOffsetMinutes
        var tst = localMinutes + timeOffset
        while tst < 0 { tst += 1440.0 }
        tst = tst.truncatingRemainder(dividingBy: 1440.0)

        // Güneş Saat Açısı (Hour Angle)
        var ha = (tst / 4.0) - 180.0
        if ha < -180.0 { ha += 360.0 }
        let haRad = ha * .pi / 180.0

        // 4. Güneş Yüksekliği (Elevation)
        let latRad = lat * .pi / 180.0
        let sinAlt = sin(latRad) * sin(decl) + cos(latRad) * cos(decl) * cos(haRad)
        let elevationRad = asin(max(-1.0, min(1.0, sinAlt)))
        let elevation = elevationRad * 180.0 / .pi

        // 5. Güneş Azimutu (Azimuth - Kuzey=0°, Doğu=90°, Güney=180°, Batı=270°)
        let cosZenith = sin(elevationRad)
        let sinZenith = cos(elevationRad)
        var azimuth: Double = 180.0

        if sinZenith > 0.001 {
            let cosAz = (sin(decl) - sin(latRad) * cosZenith) / (cos(latRad) * sinZenith)
            let clampedCosAz = max(-1.0, min(1.0, cosAz))
            var az = acos(clampedCosAz) * 180.0 / .pi
            if ha > 0 {
                az = 360.0 - az
            }
            azimuth = az
        }

        return (elevation, azimuth)
    }

    private static func julianDay(from date: Date) -> Double {
        // Apple Reference Date = 2001-01-01T00:00:00 UTC = JD 2451910.5
        let jd0 = 2_451_910.5
        return jd0 + date.timeIntervalSinceReferenceDate / 86_400
    }

    // MARK: - Geodetic Offset

    /// Başlangıç noktasından bearing (°) yönünde distance (m) mesafedeki koordinatı döner.
    private static func destination(
        from origin: CLLocationCoordinate2D,
        bearing: Double,
        distance: Double
    ) -> CLLocationCoordinate2D {
        let R = 6_371_000.0
        let d = distance / R
        let bearingRad = bearing * .pi / 180
        let lat1 = origin.latitude * .pi / 180
        let lon1 = origin.longitude * .pi / 180

        let lat2 = asin(sin(lat1) * cos(d) + cos(lat1) * sin(d) * cos(bearingRad))
        let lon2 = lon1 + atan2(sin(bearingRad) * sin(d) * cos(lat1), cos(d) - sin(lat1) * sin(lat2))

        return CLLocationCoordinate2D(
            latitude: lat2 * 180 / .pi,
            longitude: lon2 * 180 / .pi
        )
    }

    // MARK: - 3D Building Base Footprint

    /// 3D yapının zemin üzerindeki mimari taban izdüşüm sınırını döner.
    static func buildingFootprintPolygon(
        origin: CLLocationCoordinate2D,
        azimuthDegrees: Double,
        widthMeters: Double = 20.0,
        depthMeters: Double = 16.0
    ) -> [CLLocationCoordinate2D] {
        let frontLeft = destination(from: origin, bearing: (azimuthDegrees - 90).truncatingRemainder(dividingBy: 360), distance: widthMeters / 2.0)
        let frontRight = destination(from: origin, bearing: (azimuthDegrees + 90).truncatingRemainder(dividingBy: 360), distance: widthMeters / 2.0)
        let backRight = destination(from: frontRight, bearing: (azimuthDegrees + 180).truncatingRemainder(dividingBy: 360), distance: depthMeters)
        let backLeft = destination(from: frontLeft, bearing: (azimuthDegrees + 180).truncatingRemainder(dividingBy: 360), distance: depthMeters)
        return [frontLeft, frontRight, backRight, backLeft]
    }
}
