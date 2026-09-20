// MIT License
// Copyright (c) 2025 Sinan Nergiz — Lokus

import CoreLocation
import Foundation
import MapKit

/// Birleşik adres / mahalle arama sonucu (MapKit + yerel idari veri).
struct AddressSearchHit: Identifiable, Hashable {
    enum Kind: String, Hashable {
        case neighborhood = "Mahalle"
        case village = "Köy"
        case district = "İlçe"
        case province = "İl"
        case street = "Sokak"
        case address = "Adres"
        case place = "Konum"
    }

    enum Source: Hashable {
        case mapKit(MKLocalSearchCompletion)
        case local
    }

    let id: String
    let title: String
    /// Kullanıcıya gösterilen konum satırı — örn. `Beşiktaş / İstanbul`.
    let locationLine: String
    let kind: Kind
    let coordinate: CLLocationCoordinate2D?
    let source: Source
    let rankScore: Int

    /// Liste alt satırı (eski uyumluluk).
    var subtitle: String { discriminatorText }

    /// Ayırıcı metin: her zaman ilçe / il (veya mahalle, ilçe / il).
    var discriminatorText: String {
        if !locationLine.isEmpty { return locationLine }
        return kind.rawValue
    }

    /// Listede her zaman görünen konum satırı (boş olamaz).
    var listLocationLabel: String {
        if !locationLine.isEmpty { return locationLine }
        switch kind {
        case .district: return "İlçe"
        case .province: return "İl"
        case .street, .address: return "Adres — konum net değil"
        case .neighborhood, .village: return "Mahalle — konum net değil"
        case .place: return "Konum"
        }
    }

    func hash(into hasher: inout Hasher) {
        hasher.combine(id)
    }

    static func == (lhs: AddressSearchHit, rhs: AddressSearchHit) -> Bool {
        lhs.id == rhs.id
    }
}

/// Mahalle / ilçe / sokak / adres aramasını MapKit + yerel indekslerle genişletir.
enum AddressSearchService {
    static let turkeyRegion = MKCoordinateRegion(
        center: CLLocationCoordinate2D(latitude: 39.0, longitude: 35.2),
        span: MKCoordinateSpan(latitudeDelta: 14, longitudeDelta: 22)
    )

    /// Yerel idari + yerleşim referanslarından eşleşmeler.
    static func localHits(matching query: String, limit: Int = 30) -> [AddressSearchHit] {
        let cleaned = normalizeQuery(query)
        guard cleaned.count >= 2 else { return [] }

        var hits: [AddressSearchHit] = []
        // Aynı isimli mahallelerin hepsi listelensin (İstasyon × 47 vb.).
        let settlements = settlementHits(matching: cleaned, limit: max(limit, 40))
        let districts = districtHits(matching: cleaned, limit: min(8, limit))
        let provinces = provinceHits(matching: cleaned, limit: min(3, limit))

        let key = GeoUtils.normalize(cleaned)
        let exactDistrict = districts.contains { GeoUtils.normalize($0.title) == key }
        if exactDistrict {
            hits.append(contentsOf: districts)
            hits.append(contentsOf: settlements)
        } else {
            hits.append(contentsOf: settlements)
            hits.append(contentsOf: districts)
        }
        hits.append(contentsOf: provinces)

        return dedupeAndRank(hits, limit: max(limit, 40))
    }

    /// MapKit tamamlamalarını skorlayıp Türkiye öncelikli sıralar.
    static func rankedMapKitHits(
        from completions: [MKLocalSearchCompletion],
        query: String,
        limit: Int = 8
    ) -> [AddressSearchHit] {
        let cleaned = normalizeQuery(query)
        let streetQuery = looksLikeStreetQuery(query)
        let hits = completions.compactMap { completion -> AddressSearchHit? in
            let title = completion.title
            let rawSubtitle = completion.subtitle
            let parsed = parseMapKitHierarchy(title: title, subtitle: rawSubtitle)
            let score = rankScore(
                title: title,
                locationBlob: "\(rawSubtitle) \(parsed.locationLine)",
                query: cleaned,
                isLocal: false,
                kind: parsed.kind,
                preferStreet: streetQuery
            )
            guard score > 0 else { return nil }
            return AddressSearchHit(
                id: "mk-\(title)|\(rawSubtitle)",
                title: cleanedDisplayTitle(title),
                locationLine: parsed.locationLine,
                kind: parsed.kind,
                coordinate: nil,
                source: .mapKit(completion),
                rankScore: score
            )
        }
        return dedupeAndRank(hits, limit: limit)
    }

    /// Yerel + MapKit sonuçlarını birleştirir.
    /// Mahalle sorgularında yerel eşleşmeler (ilçe/il’li) önceliklidir; kör MapKit satırları elenir.
    static func merge(local: [AddressSearchHit], mapKit: [AddressSearchHit], query: String, limit: Int = 30) -> [AddressSearchHit] {
        let streetQuery = looksLikeStreetQuery(query)
        let localSettlements = local.filter { $0.kind == .neighborhood || $0.kind == .village }
        let localAdmin = local.filter { $0.kind == .district || $0.kind == .province }

        if !streetQuery, !localSettlements.isEmpty {
            // "İstasyon" gibi tekrarlı isimlerde TÜM yerel tahminler + ilçe/iller.
            let enrichedStreets = mapKit.compactMap { hit -> AddressSearchHit? in
                guard hit.kind == .street || hit.kind == .address else { return nil }
                return enrichHitLocation(hit)
            }
            return dedupeAndRank(localAdmin + localSettlements + enrichedStreets, limit: limit)
        }

        if streetQuery {
            let streets = mapKit.map(enrichHitLocation).filter { $0.kind == .street || $0.kind == .address || !$0.locationLine.isEmpty }
            return dedupeAndRank(streets + local, limit: limit)
        }

        let enrichedMapKit = mapKit.map(enrichHitLocation).filter { !$0.locationLine.isEmpty || $0.kind == .district }
        return dedupeAndRank(local + enrichedMapKit, limit: limit)
    }

    /// MapKit satırına yerel indeksten ilçe/il basar; yoksa ham alt yazıyı kullanır.
    private static func enrichHitLocation(_ hit: AddressSearchHit) -> AddressSearchHit {
        if !hit.locationLine.isEmpty, hit.locationLine.contains("/") || hit.kind == .district || hit.kind == .province {
            return hit
        }
        let locals = SettlementReferenceStore.search(query: hit.title, limit: 1)
        if let match = locals.first, GeoUtils.namesMatch(match.name, hit.title) {
            return AddressSearchHit(
                id: hit.id,
                title: hit.title,
                locationLine: locationLine(district: match.districtName, province: match.provinceName),
                kind: match.isVillage ? .village : .neighborhood,
                coordinate: hit.coordinate ?? match.coordinate,
                source: hit.source,
                rankScore: hit.rankScore
            )
        }
        if hit.locationLine.isEmpty, case .mapKit(let completion) = hit.source {
            let raw = completion.subtitle.trimmingCharacters(in: .whitespacesAndNewlines)
            if !raw.isEmpty {
                return AddressSearchHit(
                    id: hit.id,
                    title: hit.title,
                    locationLine: raw,
                    kind: hit.kind,
                    coordinate: hit.coordinate,
                    source: hit.source,
                    rankScore: hit.rankScore
                )
            }
        }
        return hit
    }

    static func normalizeQuery(_ query: String) -> String {
        var value = query.trimmingCharacters(in: .whitespacesAndNewlines)
        let suffixes = [
            " mahallesi", " mahalle", " mah.", " mh.", " mh",
            " köyü", " koyu", " köy", " koy",
            " ilçesi", " ilce", " ilçe",
            " sokak", " sk.", " sk", " caddesi", " cadde", " cd.", " cd",
            " bulvarı", " bulvari", " blv.",
        ]
        let lower = GeoUtils.turkishLowercased(value)
        for suffix in suffixes where lower.hasSuffix(suffix) {
            value = String(value.dropLast(suffix.count)).trimmingCharacters(in: .whitespacesAndNewlines)
            break
        }
        return value
    }

    static func looksLikeStreetQuery(_ query: String) -> Bool {
        let lower = GeoUtils.turkishLowercased(query)
        let hints = ["sokak", "sk.", " sk", "cadde", "caddesi", "cd.", " cd", "bulvar", "blv", "meydan", "apartman", " no:", " no "]
        if hints.contains(where: { lower.contains($0) }) { return true }
        // "Bağdat Cad" / "Moda Sk 12" gibi çok kelimeli adresler
        let parts = query.split(whereSeparator: { $0.isWhitespace }).filter { !$0.isEmpty }
        return parts.count >= 2 && query.count >= 5
    }

    /// Gönderimde ek MapKit sorguları.
    static func expandedNaturalLanguageQueries(for query: String) -> [String] {
        let base = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !base.isEmpty else { return [] }
        let cleaned = normalizeQuery(base)
        var queries = [base]
        if cleaned.caseInsensitiveCompare(base) != .orderedSame {
            queries.append(cleaned)
        }
        if looksLikeStreetQuery(base) {
            queries.append("\(cleaned), Türkiye")
            queries.append("\(base), Türkiye")
        } else {
            queries.append("\(cleaned) Mahallesi")
            queries.append("\(cleaned) Mahallesi Türkiye")
            queries.append("\(cleaned) Türkiye")
        }
        var seen = Set<String>()
        return queries.filter { seen.insert(GeoUtils.normalize($0)).inserted }
    }

    // MARK: - Private local hits

    private static func settlementHits(matching query: String, limit: Int) -> [AddressSearchHit] {
        SettlementReferenceStore.search(query: query, limit: limit).map { item in
            let kind: AddressSearchHit.Kind = item.isVillage ? .village : .neighborhood
            let location = locationLine(district: item.districtName, province: item.provinceName)
            return AddressSearchHit(
                id: "settlement-\(item.id)",
                title: item.name,
                locationLine: location,
                kind: kind,
                coordinate: item.coordinate,
                source: .local,
                rankScore: rankScore(
                    title: item.name,
                    locationBlob: location,
                    query: query,
                    isLocal: true,
                    kind: kind,
                    preferStreet: false
                ) + 30
            )
        }
    }

    private static func districtHits(matching query: String, limit: Int) -> [AddressSearchHit] {
        guard let index = try? AdministrativeDataStore.shared.loadIndex() else { return [] }
        var hits: [AddressSearchHit] = []
        for province in index.provinces {
            for district in province.districts {
                let location = province.name
                let score = rankScore(
                    title: district.name,
                    locationBlob: location,
                    query: query,
                    isLocal: true,
                    kind: .district,
                    preferStreet: false
                )
                guard score >= 50 else { continue }
                let key = "\(GeoUtils.normalize(province.name))|\(GeoUtils.normalize(district.name))"
                let coordinate = DistrictCenterReferenceStore.coordinate(forDistrictKey: key)
                hits.append(
                    AddressSearchHit(
                        id: "district-\(district.apiId)",
                        title: district.name,
                        locationLine: location,
                        kind: .district,
                        coordinate: coordinate,
                        source: .local,
                        rankScore: score + (GeoUtils.normalize(district.name) == GeoUtils.normalize(query) ? 50 : 25)
                    )
                )
            }
        }
        return hits.sorted { $0.rankScore > $1.rankScore }.prefix(limit).map { $0 }
    }

    private static func provinceHits(matching query: String, limit: Int) -> [AddressSearchHit] {
        guard let index = try? AdministrativeDataStore.shared.loadIndex() else { return [] }
        var hits: [AddressSearchHit] = []
        for province in index.provinces {
            let score = rankScore(
                title: province.name,
                locationBlob: "Türkiye",
                query: query,
                isLocal: true,
                kind: .province,
                preferStreet: false
            )
            guard score >= 60 else { continue }
            hits.append(
                AddressSearchHit(
                    id: "province-\(province.plateNumber)",
                    title: province.name,
                    locationLine: "\(province.districts.count) ilçe",
                    kind: .province,
                    coordinate: ProvinceMapFocus.defaultCoordinate(for: province),
                    source: .local,
                    rankScore: score + 10
                )
            )
        }
        return hits.sorted { $0.rankScore > $1.rankScore }.prefix(limit).map { $0 }
    }

    // MARK: - Formatting / parsing

    private static func locationLine(district: String?, province: String?) -> String {
        let d = cleanedAdminName(district)
        let p = cleanedAdminName(province)
        switch (d, p) {
        case let (d?, p?) where GeoUtils.namesMatch(d, p):
            return p
        case let (d?, p?):
            return "\(d) / \(p)"
        case let (d?, nil):
            return d
        case let (nil, p?):
            return p
        default:
            return ""
        }
    }

    private static func cleanedAdminName(_ value: String?) -> String? {
        guard let value else { return nil }
        let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, trimmed != "—" else { return nil }
        let key = GeoUtils.normalize(trimmed)
        if key == "turkiye" || key == "turkey" || key == "tr" { return nil }
        return trimmed
    }

    private static func cleanedDisplayTitle(_ title: String) -> String {
        title
            .replacingOccurrences(of: " Mahallesi", with: "")
            .replacingOccurrences(of: " mahallesi", with: "")
            .trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private struct ParsedHierarchy {
        let kind: AddressSearchHit.Kind
        let locationLine: String
    }

    /// MapKit TR formatlarını ayrıştırır: `Caddebostan, Kadıköy, İstanbul, Türkiye` vb.
    private static func parseMapKitHierarchy(title: String, subtitle: String) -> ParsedHierarchy {
        let cleanedTitle = normalizeQuery(title)
        let titleLower = GeoUtils.turkishLowercased(title)
        let streetHints = ["sokak", "sk.", "cadde", "caddesi", "cd.", "bulvar", "blv", "meydan", "apartman"]
        let looksStreet = streetHints.contains(where: { titleLower.contains($0) })
            || (titleLower.contains("sok") && title.count <= 40)

        // Yerel mahalle eşleşmesi — kısa isimlerde; sokak satırlarında atla.
        if !looksStreet, !cleanedTitle.isEmpty, cleanedTitle.count <= 28 {
            let locals = SettlementReferenceStore.search(query: cleanedTitle, limit: 6)
            if let match = locals.first(where: {
                GeoUtils.namesMatch($0.name, cleanedTitle) || GeoUtils.namesMatch($0.name, title)
            }) {
                let kind: AddressSearchHit.Kind = match.isVillage ? .village : .neighborhood
                return ParsedHierarchy(
                    kind: kind,
                    locationLine: locationLine(district: match.districtName, province: match.provinceName)
                )
            }
            if let districtMatch = quickDistrictMatch(cleanedTitle) {
                return ParsedHierarchy(kind: .district, locationLine: districtMatch)
            }
        }

        let parts = splitAdminParts(subtitle)
        let looksSettlement = titleLower.contains("mahalle")
            || titleLower.contains("mah.")
            || titleLower.hasSuffix(" mh")
            || titleLower.contains("köy")
            || titleLower.contains("koy ")

        if looksStreet {
            if parts.count >= 3 {
                let province = parts[parts.count - 1]
                let district = parts[parts.count - 2]
                let mahalle = parts[parts.count - 3]
                let line: String
                if !GeoUtils.namesMatch(mahalle, district) {
                    line = "\(mahalle), \(district) / \(province)"
                } else {
                    line = locationLine(district: district, province: province)
                }
                return ParsedHierarchy(kind: .street, locationLine: line)
            }
            if parts.count == 2 {
                return ParsedHierarchy(kind: .street, locationLine: locationLine(district: parts[0], province: parts[1]))
            }
            if parts.count == 1 {
                return ParsedHierarchy(kind: .street, locationLine: parts[0])
            }
            return ParsedHierarchy(kind: .street, locationLine: subtitle.isEmpty ? "Türkiye" : subtitle)
        }

        if looksSettlement {
            if parts.count >= 2 {
                return ParsedHierarchy(kind: .neighborhood, locationLine: locationLine(district: parts[0], province: parts[1]))
            }
            if parts.count == 1 {
                return ParsedHierarchy(kind: .neighborhood, locationLine: parts[0])
            }
        }

        if parts.count >= 2 {
            // Tipik: ilçe, il
            return ParsedHierarchy(kind: .place, locationLine: locationLine(district: parts[0], province: parts[1]))
        }
        if parts.count == 1 {
            return ParsedHierarchy(kind: .place, locationLine: parts[0])
        }
        return ParsedHierarchy(kind: .address, locationLine: subtitle.isEmpty ? "Harita sonucu" : subtitle)
    }

    private static func splitAdminParts(_ subtitle: String) -> [String] {
        let normalized = subtitle
            .replacingOccurrences(of: " / ", with: ",")
            .replacingOccurrences(of: " - ", with: ",")
        var parts = normalized
            .split(whereSeparator: { $0 == "," || $0 == "·" })
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { part in
                let key = GeoUtils.normalize(part)
                return !part.isEmpty
                    && key != "turkiye"
                    && key != "turkey"
                    && key != "tr"
            }

        // "Kadıköy İstanbul" gibi virgülsüz MapKit satırları
        if parts.count == 1 {
            let tokens = parts[0].split(separator: " ").map(String.init)
            if tokens.count >= 2, tokens.count <= 4 {
                // Son iki token ilçe / il olabilir
                let maybeProvince = tokens.last!
                if isLikelyProvinceName(maybeProvince) {
                    let district = tokens.dropLast().joined(separator: " ")
                    parts = [district, maybeProvince]
                }
            }
        }
        return parts
    }

    private static func quickDistrictMatch(_ name: String) -> String? {
        guard let index = try? AdministrativeDataStore.shared.loadIndex() else { return nil }
        let key = GeoUtils.normalize(name)
        for province in index.provinces {
            if province.districts.contains(where: { GeoUtils.normalize($0.name) == key }) {
                return province.name
            }
        }
        return nil
    }

    private static func isLikelyProvinceName(_ name: String) -> Bool {
        guard let index = try? AdministrativeDataStore.shared.loadIndex() else { return false }
        let key = GeoUtils.normalize(name)
        return index.provinces.contains { GeoUtils.normalize($0.name) == key }
    }

    private static func rankScore(
        title: String,
        locationBlob: String,
        query: String,
        isLocal: Bool,
        kind: AddressSearchHit.Kind,
        preferStreet: Bool
    ) -> Int {
        let q = GeoUtils.normalize(query)
        guard !q.isEmpty else { return isLocal ? 10 : 0 }
        let t = GeoUtils.normalize(title)
        let s = GeoUtils.normalize(locationBlob)
        var score = 0
        if t == q { score += 100 }
        else if t.hasPrefix(q) { score += 80 }
        else if t.contains(q) { score += 55 }
        else if GeoUtils.namesMatch(title, query) { score += 70 }
        else if s.contains(q) { score += 35 }
        else { return 0 }

        let blob = "\(title) \(locationBlob)".lowercased()
        if blob.contains("türkiye") || blob.contains("turkey") || isLocal {
            score += 25
        }
        let foreignHints = ["usa", "united states", "germany", "deutschland", "france", "uk ", "united kingdom"]
        if foreignHints.contains(where: { blob.contains($0) }) {
            score -= 50
        }
        if isLocal { score += 15 }

        let provinceBlob = s
        if provinceBlob.contains("istanbul") { score += 12 }
        else if provinceBlob.contains("ankara") || provinceBlob.contains("izmir") { score += 8 }
        else if provinceBlob.contains("antalya") || provinceBlob.contains("mugla") || provinceBlob.contains("bursa") {
            score += 4
        }

        if preferStreet {
            if kind == .street || kind == .address { score += 30 }
            else { score -= 10 }
        } else if kind == .neighborhood || kind == .district {
            score += 8
        }

        return score
    }

    private static func dedupeAndRank(_ hits: [AddressSearchHit], limit: Int) -> [AddressSearchHit] {
        var best: [String: AddressSearchHit] = [:]
        for hit in hits {
            // Aynı mahalle adı farklı ilçelerde ayrı kalsın.
            let key = [
                GeoUtils.normalize(hit.title),
                GeoUtils.normalize(hit.locationLine),
                hit.kind.rawValue,
            ].joined(separator: "|")
            if let existing = best[key] {
                if hit.rankScore > existing.rankScore { best[key] = hit }
            } else {
                best[key] = hit
            }
        }
        return best.values.sorted { $0.rankScore > $1.rankScore }.prefix(limit).map { $0 }
    }
}
