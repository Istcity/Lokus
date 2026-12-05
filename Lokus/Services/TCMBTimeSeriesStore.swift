// MIT License
// Copyright (c) 2025 Sinan Nergiz — Lokus

import Foundation

struct TCMBTimeSeriesPoint: Codable, Identifiable, Equatable {
    var id: String { period }
    let period: String
    let housePricePerM2: Double
}

/// TCMB EVDS aylık seri önbelleği + sentetik geri projeksiyon (API entegrasyonu dışı yedek).
enum TCMBTimeSeriesStore {
    private static let storageKey = "tcmb_price_series_by_plate"

    static func series(forPlate plate: Int, months: Int = 60) -> [TCMBTimeSeriesPoint] {
        let cached = loadMap()[plate] ?? []
        if cached.count >= 6 {
            return Array(cached.suffix(months))
        }
        guard let current = TCMBReferenceStore.cachedPrice(forPlate: plate) else { return [] }
        return syntheticSeries(
            currentPrice: current.housePricePerM2,
            months: months,
            annualGrowthPercent: 12
        )
    }

    static func persistBulkEVDSItems(_ items: [[String: Any]]) {
        var map = loadMap()
        for plate in 1...81 {
            guard let suffix = plateFieldSuffix[plate] else { continue }
            let field = "TP_BIRIMFIYAT_\(suffix)"
            var points: [TCMBTimeSeriesPoint] = []
            for row in items {
                guard let raw = row[field] as? String,
                      let value = Double(raw), value > 0,
                      let period = row["Tarih"] as? String else { continue }
                points.append(TCMBTimeSeriesPoint(period: period, housePricePerM2: round(value)))
            }
            if !points.isEmpty {
                map[plate] = points
            }
        }
        if let trItems = items.compactMap({ row -> TCMBTimeSeriesPoint? in
            guard let raw = row["TP_BIRIMFIYAT_TR"] as? String,
                  let value = Double(raw), value > 0,
                  let period = row["Tarih"] as? String else { return nil }
            return TCMBTimeSeriesPoint(period: period, housePricePerM2: round(value))
        }) as [TCMBTimeSeriesPoint]?, !trItems.isEmpty {
            map[0] = trItems
        }
        saveMap(map)
    }

    static func districtIndexedSeries(
        plate: Int,
        districtMultiplier: Double,
        months: Int = 60
    ) -> [TCMBTimeSeriesPoint] {
        series(forPlate: plate, months: months).map {
            TCMBTimeSeriesPoint(
                period: $0.period,
                housePricePerM2: round($0.housePricePerM2 * districtMultiplier / 500) * 500
            )
        }
    }

    private static let yearMonthFormatter: DateFormatter = {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.dateFormat = "yyyy-MM"
        return f
    }()

    private static func syntheticSeries(
        currentPrice: Double,
        months: Int,
        annualGrowthPercent: Double
    ) -> [TCMBTimeSeriesPoint] {
        let monthlyGrowth = pow(1 + annualGrowthPercent / 100, 1.0 / 12.0) - 1
        var points: [TCMBTimeSeriesPoint] = []
        let formatter = Self.yearMonthFormatter
        let calendar = Calendar.current
        for offset in stride(from: months - 1, through: 0, by: -1) {
            guard let date = calendar.date(byAdding: .month, value: -offset, to: Date()) else { continue }
            let price = currentPrice / pow(1 + monthlyGrowth, Double(offset))
            points.append(
                TCMBTimeSeriesPoint(
                    period: formatter.string(from: date),
                    housePricePerM2: round(price / 500) * 500
                )
            )
        }
        return points
    }

    private static func loadMap() -> [Int: [TCMBTimeSeriesPoint]] {
        guard let data = UserDefaults.standard.data(forKey: storageKey),
              let raw = try? JSONDecoder().decode([String: [TCMBTimeSeriesPoint]].self, from: data) else {
            return [:]
        }
        return raw.reduce(into: [:]) { result, pair in
            if let id = Int(pair.key) { result[id] = pair.value }
        }
    }

    private static func saveMap(_ map: [Int: [TCMBTimeSeriesPoint]]) {
        let raw = map.reduce(into: [String: [TCMBTimeSeriesPoint]]()) {
            $0[String($1.key)] = $1.value
        }
        if let data = try? JSONEncoder().encode(raw) {
            UserDefaults.standard.set(data, forKey: storageKey)
        }
    }

    private static let plateFieldSuffix: [Int: String] = [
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
}
