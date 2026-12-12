// MIT License
// Copyright (c) 2025 Sinan Nergiz — Lokus

import CoreLocation
import Foundation

/// TCMB EVDS3 il düzeyi konut m² fiyatı (ücretsiz resmi kaynak).
struct TCMBProvincePriceReference: Codable, Equatable {
    let plateNumber: Int
    let provinceName: String
    let housePricePerM2: Double
    let period: String
    let source: String
    let fetchedAt: Date
    let isInterpolated: Bool?

    enum CodingKeys: String, CodingKey {
        case plateNumber, provinceName, housePricePerM2, period, source, fetchedAt, isInterpolated
    }

    init(
        plateNumber: Int,
        provinceName: String,
        housePricePerM2: Double,
        period: String,
        source: String,
        fetchedAt: Date,
        isInterpolated: Bool = false
    ) {
        self.plateNumber = plateNumber
        self.provinceName = provinceName
        self.housePricePerM2 = housePricePerM2
        self.period = period
        self.source = source
        self.fetchedAt = fetchedAt
        self.isInterpolated = isInterpolated
    }
}

/// TCMB referans fiyat önbelleği — backend veya doğrudan EVDS3.
@MainActor
final class TCMBReferenceStore: ObservableObject {
    static let shared = TCMBReferenceStore()

    @Published private(set) var cache: [Int: TCMBProvincePriceReference] = [:]

    private let storageKey = "tcmb_province_price_cache"
    private let ttl: TimeInterval = 24 * 3600
    private var inFlightRefreshAllTask: Task<Void, Never>?

    private init() {
        load()
    }

    func price(forPlate plate: Int) -> TCMBProvincePriceReference? {
        Self.resolvedPrice(forPlate: plate)
    }

    /// PriceEngine gibi arka plan bağlamlarından güvenle okunabilir.
    nonisolated static func cachedPrice(forPlate plate: Int) -> TCMBProvincePriceReference? {
        resolvedPrice(forPlate: plate)
    }

    /// Önbellek + gömülü TCMB + yakın il ortalaması.
    nonisolated static func resolvedPrice(
        forPlate plate: Int,
        adminProvinceAvg: Double? = nil
    ) -> TCMBProvincePriceReference? {
        if let ref = loadCachedMap()[plate], !isExpired(ref) {
            return ref
        }
        if let bundled = bundledPrice(forPlate: plate) {
            return bundled
        }
        return interpolate(
            forPlate: plate,
            adminProvinceAvg: adminProvinceAvg,
            cached: loadCachedMap()
        )
    }

    func refreshIfNeeded(plate: Int) async {
        if let cached = price(forPlate: plate),
           cached.isInterpolated != true,
           !Self.isExpired(cached) {
            return
        }
        await refresh(plate: plate)
    }

    func refresh(plate: Int) async {
        if let backend = await fetchFromBackend(plate: plate) {
            store(backend)
            return
        }
        if let direct = await fetchDirectEVDS(plate: plate) {
            store(direct)
            return
        }
        if let fallback = Self.interpolate(
            forPlate: plate,
            adminProvinceAvg: nil,
            cached: cache
        ) {
            store(fallback)
        }
    }

    func refreshAllProvinces() async {
        if let existing = inFlightRefreshAllTask {
            await existing.value
            return
        }
        let task = Task { [weak self] in
            guard let self else { return }
            await self.refreshBulkFromEVDS()
            let missingPlates = (1...81).filter {
                self.cache[$0] == nil || self.cache[$0]?.isInterpolated == true
            }
            for batchStart in stride(from: 0, to: missingPlates.count, by: 8) {
                let batch = Array(missingPlates[batchStart..<min(batchStart + 8, missingPlates.count)])
                let results = await withTaskGroup(of: (Int, TCMBProvincePriceReference?).self) { group in
                    for plate in batch {
                        group.addTask {
                            let fetched = await self.fetchFromBackend(plate: plate)
                            return (plate, fetched)
                        }
                    }
                    var collected: [(Int, TCMBProvincePriceReference?)] = []
                    for await item in group {
                        collected.append(item)
                    }
                    return collected
                }
                for (plate, backend) in results {
                    if let backend {
                        self.store(backend)
                    } else if let fallback = Self.interpolate(
                        forPlate: plate,
                        adminProvinceAvg: self.adminAvg(for: plate),
                        cached: self.cache
                    ) {
                        self.store(fallback)
                    }
                }
            }
        }
        inFlightRefreshAllTask = task
        await task.value
        inFlightRefreshAllTask = nil
    }

    func refreshAllMajorProvinces() async {
        await refreshAllProvinces()
    }

    private func adminAvg(for plate: Int) -> Double? {
        guard let index = try? AdministrativeDataStore.shared.loadIndex(),
              let province = index.provinces.first(where: { $0.plateNumber == plate }) else {
            return nil
        }
        return PriceCalibrationStore.provincePrice(
            from: province.avgHousePrice,
            plateNumber: plate
        )
    }

    private func store(_ ref: TCMBProvincePriceReference) {
        cache[ref.plateNumber] = ref
        persist()
    }

    private static let evdsDateFormatter: DateFormatter = {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.dateFormat = "dd-MM-yyyy"
        return f
    }()

    private static let isoDateFormatter = ISO8601DateFormatter()

    private func refreshBulkFromEVDS() async {
        guard let key = AppConfiguration.tcmbEVDSAPIKey else { return }

        let end = Date()
        let start = Calendar.current.date(byAdding: .month, value: -18, to: end) ?? end
        let fmt = Self.evdsDateFormatter
        let path = "datagroup=bie_birimfiyat&startDate=\(fmt.string(from: start))&endDate=\(fmt.string(from: end))&type=json"
        guard let url = URL(string: "https://evds3.tcmb.gov.tr/igmevdsms-dis/\(path)") else { return }

        var request = URLRequest(url: url)
        request.setValue(key, forHTTPHeaderField: "key")
        request.timeoutInterval = 30

        do {
            let (data, response) = try await URLSession.shared.data(for: request)
            guard let http = response as? HTTPURLResponse, http.statusCode == 200 else { return }
            guard let root = try JSONSerialization.jsonObject(with: data) as? [String: Any],
                  let items = root["items"] as? [[String: Any]] else { return }

            TCMBTimeSeriesStore.persistBulkEVDSItems(items)

            guard let latest = items.last else { return }
            let period = latest["Tarih"] as? String ?? "—"

            for (plate, suffix) in Self.plateToFieldSuffix {
                let field = "TP_BIRIMFIYAT_\(suffix)"
                guard let raw = latest[field] as? String,
                      let value = Double(raw), value > 0 else { continue }
                store(
                    TCMBProvincePriceReference(
                        plateNumber: plate,
                        provinceName: Self.plateToName[plate] ?? "İl \(plate)",
                        housePricePerM2: round(value),
                        period: period,
                        source: "TCMB EVDS — Konut Birim Fiyatları",
                        fetchedAt: Date()
                    )
                )
            }

            if let trRaw = latest["TP_BIRIMFIYAT_TR"] as? String,
               let trValue = Double(trRaw), trValue > 0 {
                store(
                    TCMBProvincePriceReference(
                        plateNumber: 0,
                        provinceName: "Türkiye",
                        housePricePerM2: round(trValue),
                        period: period,
                        source: "TCMB EVDS — Türkiye ortalaması",
                        fetchedAt: Date()
                    )
                )
            }
        } catch {}
    }

    private func fetchFromBackend(plate: Int) async -> TCMBProvincePriceReference? {
        guard let json = await BackendReferenceService.shared.fetchTCMBProvince(plate: plate) else {
            return nil
        }
        return decode(json)
    }

    private func fetchDirectEVDS(plate: Int) async -> TCMBProvincePriceReference? {
        guard let key = AppConfiguration.tcmbEVDSAPIKey,
              let suffix = Self.plateToFieldSuffix[plate] else { return nil }

        let end = Date()
        let start = Calendar.current.date(byAdding: .month, value: -18, to: end) ?? end
        let fmt = Self.evdsDateFormatter
        let field = "TP_BIRIMFIYAT_\(suffix)"
        let path = "datagroup=bie_birimfiyat&startDate=\(fmt.string(from: start))&endDate=\(fmt.string(from: end))&type=json"
        guard let url = URL(string: "https://evds3.tcmb.gov.tr/igmevdsms-dis/\(path)") else { return nil }

        var request = URLRequest(url: url)
        request.setValue(key, forHTTPHeaderField: "key")
        request.timeoutInterval = 20

        do {
            let (data, response) = try await URLSession.shared.data(for: request)
            guard let http = response as? HTTPURLResponse, http.statusCode == 200 else { return nil }
            guard let root = try JSONSerialization.jsonObject(with: data) as? [String: Any],
                  let items = root["items"] as? [[String: Any]] else { return nil }

            for row in items.reversed() {
                guard let raw = row[field] as? String, let value = Double(raw), value > 0 else { continue }
                let period = row["Tarih"] as? String ?? "—"
                return TCMBProvincePriceReference(
                    plateNumber: plate,
                    provinceName: Self.plateToName[plate] ?? "İl \(plate)",
                    housePricePerM2: round(value),
                    period: period,
                    source: "TCMB EVDS — Konut Birim Fiyatları",
                    fetchedAt: Date()
                )
            }
        } catch {
            return nil
        }
        return nil
    }

    nonisolated private static func interpolate(
        forPlate plate: Int,
        adminProvinceAvg: Double?,
        cached: [Int: TCMBProvincePriceReference]
    ) -> TCMBProvincePriceReference? {
        guard let target = provinceCentroids[plate] else { return nil }

        var weightedSum = 0.0
        var weightTotal = 0.0
        var latestPeriod = "—"

        for (otherPlate, ref) in cached where otherPlate != plate && otherPlate != 0 && !isExpired(ref) {
            guard let coord = provinceCentroids[otherPlate] else { continue }
            let dist = haversine(
                from: target,
                to: coord
            )
            guard dist > 0.5 else { continue }
            let weight = 1.0 / (dist * dist)
            weightedSum += ref.housePricePerM2 * weight
            weightTotal += weight
            latestPeriod = ref.period
        }

        var estimates: [Double] = []
        if weightTotal > 0 {
            estimates.append(weightedSum / weightTotal)
        }

        if let national = cached[0], !isExpired(national) {
            estimates.append(national.housePricePerM2)
        }

        if let admin = adminProvinceAvg, admin > 0 {
            estimates.append(admin)
        }

        guard !estimates.isEmpty else { return nil }

        let blended = estimates.reduce(0, +) / Double(estimates.count)
        return TCMBProvincePriceReference(
            plateNumber: plate,
            provinceName: plateToName[plate] ?? "İl \(plate)",
            housePricePerM2: round(blended / 500) * 500,
            period: latestPeriod,
            source: "Yakın iller + piyasa ortalaması (tahmini)",
            fetchedAt: Date(),
            isInterpolated: true
        )
    }

    nonisolated private static func haversine(from a: (lat: Double, lng: Double), to b: (lat: Double, lng: Double)) -> Double {
        let coordA = CLLocationCoordinate2D(latitude: a.lat, longitude: a.lng)
        let coordB = CLLocationCoordinate2D(latitude: b.lat, longitude: b.lng)
        return GeoUtils.haversineDistance(from: coordA, to: coordB)
    }

    nonisolated private static func isExpired(_ ref: TCMBProvincePriceReference) -> Bool {
        Date().timeIntervalSince(ref.fetchedAt) > 24 * 3600
    }

    nonisolated private static func bundledPrice(forPlate plate: Int) -> TCMBProvincePriceReference? {
        guard let data = VerifiedDataStore.shared.dataPreferringCache(
            bundleResource: "tcmb_province_prices",
            cacheKey: "tcmb_province_prices"
        ),
              let index = try? JSONDecoder().decode(BundledTCMBIndex.self, from: data),
              let entry = index.provinces[String(plate)] else {
            return nil
        }
        return TCMBProvincePriceReference(
            plateNumber: plate,
            provinceName: entry.provinceName,
            housePricePerM2: entry.housePricePerM2,
            period: index.period,
            source: "TCMB EVDS — gömülü resmi referans",
            fetchedAt: index.parsedDate,
            isInterpolated: false
        )
    }

    private struct BundledTCMBEntry: Codable {
        let plateNumber: Int
        let provinceName: String
        let housePricePerM2: Double
        let period: String
    }

    private struct BundledTCMBIndex: Codable {
        let period: String
        let lastUpdated: String
        let provinces: [String: BundledTCMBEntry]

        var parsedDate: Date {
            TCMBReferenceStore.isoDateFormatter.date(from: lastUpdated) ?? Date.distantPast
        }
    }

    nonisolated private static func loadCachedMap() -> [Int: TCMBProvincePriceReference] {
        guard let data = UserDefaults.standard.data(forKey: "tcmb_province_price_cache"),
              let raw = try? JSONDecoder().decode([String: TCMBProvincePriceReference].self, from: data) else {
            return [:]
        }
        return raw.reduce(into: [:]) { result, pair in
            if let id = Int(pair.key) { result[id] = pair.value }
        }
    }

    private func decode(_ json: [String: Any]) -> TCMBProvincePriceReference? {
        guard let plate = json["plateNumber"] as? Int,
              let name = json["provinceName"] as? String,
              let price = json["housePricePerM2"] as? Double,
              let period = json["period"] as? String,
              let source = json["source"] as? String else { return nil }
        return TCMBProvincePriceReference(
            plateNumber: plate,
            provinceName: name,
            housePricePerM2: price,
            period: period,
            source: source,
            fetchedAt: Date()
        )
    }

    private func load() {
        cache = Self.loadCachedMap()
    }

    private func persist() {
        let raw = cache.reduce(into: [String: TCMBProvincePriceReference]()) {
            $0[String($1.key)] = $1.value
        }
        if let data = try? JSONEncoder().encode(raw) {
            UserDefaults.standard.set(data, forKey: storageKey)
        }
    }

    private static let plateToName: [Int: String] = [
        1: "Adana", 2: "Adıyaman", 3: "Afyonkarahisar", 4: "Ağrı", 5: "Amasya",
        6: "Ankara", 7: "Antalya", 8: "Artvin", 9: "Aydın", 10: "Balıkesir",
        11: "Bilecik", 12: "Bingöl", 13: "Bitlis", 14: "Bolu", 15: "Burdur",
        16: "Bursa", 17: "Çanakkale", 18: "Çankırı", 19: "Çorum", 20: "Denizli",
        21: "Diyarbakır", 22: "Edirne", 23: "Elazığ", 24: "Erzincan", 25: "Erzurum",
        26: "Eskişehir", 27: "Gaziantep", 28: "Giresun", 29: "Gümüşhane", 30: "Hakkâri",
        31: "Hatay", 32: "Isparta", 33: "Mersin", 34: "İstanbul", 35: "İzmir",
        36: "Kars", 37: "Kastamonu", 38: "Kayseri", 39: "Kırklareli", 40: "Kırşehir",
        41: "Kocaeli", 42: "Konya", 43: "Kütahya", 44: "Malatya", 45: "Manisa",
        46: "Kahramanmaraş", 47: "Mardin", 48: "Muğla", 49: "Muş", 50: "Nevşehir",
        51: "Niğde", 52: "Ordu", 53: "Rize", 54: "Sakarya", 55: "Samsun", 56: "Siirt",
        57: "Sinop", 58: "Sivas", 59: "Tekirdağ", 60: "Tokat", 61: "Trabzon",
        62: "Tunceli", 63: "Şanlıurfa", 64: "Uşak", 65: "Van", 66: "Yozgat",
        67: "Zonguldak", 68: "Aksaray", 69: "Bayburt", 70: "Karaman", 71: "Kırıkkale",
        72: "Batman", 73: "Şırnak", 74: "Bartın", 75: "Ardahan", 76: "Iğdır",
        77: "Yalova", 78: "Karabük", 79: "Kilis", 80: "Osmaniye", 81: "Düzce",
    ]

    private static let plateToFieldSuffix: [Int: String] = [
        1: "ADANA", 6: "ANK", 7: "ANTALYA", 16: "BURSA", 27: "ANTEP",
        33: "MERSIN", 34: "IST", 35: "IZM", 41: "KOCAELI", 48: "MUGLA",
        2: "ADIYAMAN", 3: "AFYON", 4: "AGRI", 5: "AMASYA", 8: "ARTVIN",
        9: "AYDIN", 10: "BALIKESIR", 11: "BILECIK", 12: "BINGOL", 13: "BITLIS",
        14: "BOLU", 15: "BURDUR", 17: "CANAKKALE", 18: "CANKIRI", 19: "CORUM",
        20: "DENIZLI", 21: "DIYARBAKIR", 22: "EDIRNE", 23: "ELAZIG", 24: "ERZINCAN",
        25: "ERZURUM", 26: "ESKISEHIR", 28: "GIRESUN", 29: "GUMUSHANE", 30: "HAKKARI",
        31: "HATAY", 32: "ISPARTA", 36: "KARS", 37: "KASTAMONU", 38: "KAYSERI",
        39: "KIRKLARELI", 40: "KIRSEHIR", 42: "KONYA", 43: "KUTAHYA", 44: "MALATYA",
        45: "MANISA", 46: "MARAS", 47: "MARDIN", 49: "MUS", 50: "NEVSEHIR",
        51: "NIGDE", 52: "ORDU", 53: "RIZE", 54: "SAKARYA", 55: "SAMSUN",
        56: "SIIRT", 57: "SINOP", 58: "SIVAS", 59: "TEKIRDAG", 60: "TOKAT",
        61: "TRABZON", 62: "TUNCELI", 63: "URFA", 64: "USAK", 65: "VAN",
        66: "YOZGAT", 67: "ZONGULDAK", 68: "AKSARAY", 69: "BAYBURT", 70: "KARAMAN",
        71: "KIRIKKALE", 72: "BATMAN", 73: "SIRNAK", 74: "BARTIN", 75: "ARDAHAN",
        76: "IGDIR", 77: "YALOVA", 78: "KARABUK", 79: "KILIS", 80: "OSMANIYE", 81: "DUZCE",
    ]

    private static let provinceCentroids: [Int: (lat: Double, lng: Double)] = [
        1: (37.0, 35.32), 2: (37.76, 38.28), 3: (38.75, 30.56), 4: (39.72, 43.05),
        5: (40.65, 35.84), 6: (39.93, 32.86), 7: (36.90, 30.71), 8: (41.18, 41.82),
        9: (37.86, 27.84), 10: (39.65, 27.88), 11: (40.15, 29.98), 12: (38.89, 40.50),
        13: (38.40, 42.11), 14: (40.74, 31.61), 15: (37.72, 30.29), 16: (40.19, 29.06),
        17: (40.16, 26.41), 18: (40.60, 33.61), 19: (40.55, 34.96), 20: (37.78, 29.09),
        21: (37.91, 40.23), 22: (41.68, 26.56), 23: (38.68, 39.23), 24: (39.75, 39.50),
        25: (39.90, 41.27), 26: (39.78, 30.52), 27: (37.07, 37.38), 28: (40.91, 38.39),
        29: (40.46, 39.48), 30: (37.57, 43.74), 31: (36.40, 36.35), 32: (37.76, 30.56),
        33: (36.81, 34.64), 34: (41.01, 28.98), 35: (38.42, 27.14), 36: (40.60, 43.10),
        37: (41.39, 33.78), 38: (38.73, 35.48), 39: (41.73, 27.22), 40: (39.14, 34.17),
        41: (40.85, 29.88), 42: (37.87, 32.48), 43: (39.42, 29.98), 44: (38.36, 38.31),
        45: (38.62, 27.43), 46: (37.59, 36.94), 47: (37.32, 40.72), 48: (37.22, 28.36),
        49: (38.74, 41.51), 50: (38.62, 34.72), 51: (37.97, 34.68), 52: (40.98, 37.88),
        53: (41.02, 40.52), 54: (40.76, 30.38), 55: (41.29, 36.33), 56: (37.93, 41.95),
        57: (42.03, 35.16), 58: (39.75, 37.02), 59: (40.98, 27.51), 60: (40.32, 36.55),
        61: (41.00, 39.72), 62: (39.11, 39.54), 63: (37.16, 38.80), 64: (38.68, 29.41),
        65: (38.49, 43.41), 66: (39.82, 34.81), 67: (41.46, 31.80), 68: (38.37, 34.04),
        69: (40.26, 40.22), 70: (37.18, 33.23), 71: (39.85, 33.52), 72: (37.88, 41.14),
        73: (37.52, 42.46), 74: (41.63, 32.34), 75: (41.11, 42.70), 76: (40.91, 43.88),
        77: (40.65, 29.27), 78: (41.21, 32.62), 79: (36.72, 37.12), 80: (37.07, 36.25),
        81: (40.84, 31.16),
    ]
}
