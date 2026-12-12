/// 3D Bina Yüksekliği Presetleri
enum BuildingHeightPreset: String, CaseIterable, Identifiable {
    case detachedVilla = "Müstakil (7m)"
    case standardApartment = "Apartman (16m)"
    case highRise = "Yüksek (28m)"

    var id: String { rawValue }
    var heightMeters: Double {
        switch self {
        case .detachedVilla: return 7.0
        case .standardApartment: return 16.0
        case .highRise: return 28.0
        }
    }
    var floorsLabel: String {
        switch self {
        case .detachedVilla: return "2 Kat"
        case .standardApartment: return "5 Kat"
        case .highRise: return "8+ Kat"
        }
    }
    var icon: String {
        switch self {
        case .detachedVilla: return "house.fill"
        case .standardApartment: return "building.2.fill"
        case .highRise: return "building.fill"
        }
    }
}

/// Topoğrafya / Yerşekli Yamaç Presetleri
enum TerrainSlopePreset: String, CaseIterable, Identifiable {
    case flat = "Düz Zemin"
    case southSlope = "Güney Yamaç"
    case northSlope = "Kuzey Yamaç"

    var id: String { rawValue }
    var slopeDegrees: Double {
        switch self {
        case .flat: return 0.0
        case .southSlope: return 14.0
        case .northSlope: return 14.0
        }
    }
    var aspectDegrees: Double {
        switch self {
        case .flat: return 180.0
        case .southSlope: return 180.0
        case .northSlope: return 0.0
        }
    }
    var icon: String {
        switch self {
        case .flat: return "square.fill"
        case .southSlope: return "sun.max.trianglebadge.exclamationmark"
        case .northSlope: return "mountain.2.fill"
        }
    }
}

// MIT License
// Copyright (c) 2025 Sinan Nergiz — Lokus Gayrimenkul Konum Radarı

import Combine
import CoreLocation
import Foundation
import MapKit
import SwiftUI

/// Harita üzerindeki pin modeli.
struct MapPin: Identifiable, Equatable {
    let id = UUID()
    let coordinate: CLLocationCoordinate2D
    let title: String

    static func == (lhs: MapPin, rhs: MapPin) -> Bool {
        lhs.id == rhs.id
    }
}

/// Konum izni ve güncellemeleri yöneten yardımcı sınıf.
final class LocationManager: NSObject, ObservableObject, CLLocationManagerDelegate {
    @Published var authorizationStatus: CLAuthorizationStatus = .notDetermined
    @Published var currentLocation: CLLocationCoordinate2D?

    private let manager = CLLocationManager()

    override init() {
        super.init()
        manager.delegate = self
        manager.desiredAccuracy = kCLLocationAccuracyHundredMeters
        authorizationStatus = manager.authorizationStatus
    }

    func requestPermission() {
        manager.requestWhenInUseAuthorization()
    }

    func startUpdating() {
        manager.startUpdatingLocation()
    }

    func stopUpdating() {
        manager.stopUpdatingLocation()
    }

    func requestSingleLocation() {
        manager.requestLocation()
    }

    func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        authorizationStatus = manager.authorizationStatus
        if manager.authorizationStatus == .authorizedWhenInUse
            || manager.authorizationStatus == .authorizedAlways {
            manager.startUpdatingLocation()
        }
    }

    func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        guard let location = locations.last else { return }
        currentLocation = location.coordinate
    }

    func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {}
}

/// Keşfet haritası durumunu yöneten ViewModel.
@MainActor
final class MapViewModel: ObservableObject {
    @Published var region = MKCoordinateRegion(
        center: CLLocationCoordinate2D(latitude: 39.9334, longitude: 32.8597),
        span: MKCoordinateSpan(latitudeDelta: 0.08, longitudeDelta: 0.08)
    )
    @Published var mapPosition: MapCameraPosition = .automatic
    @Published var pins: [MapPin] = []
    @Published var nearestVillage: Village?
    @Published var selectedVillage: Village?
    @Published var resolvedSettlement: ResolvedSettlement?
    @Published var isLoading = false
    @Published var lastTappedCoordinate = CLLocationCoordinate2D(latitude: 39.9334, longitude: 32.8597)
    @Published var errorMessage: String?
    @Published private(set) var isFollowingUser = false
    @Published private(set) var userCoordinate: CLLocationCoordinate2D?
    @Published var faultLines: [FaultLine] = []
    @Published var showFaultLines = true
    @Published private(set) var nearestFault: (fault: FaultLine, distanceKm: Double)?
    @Published private(set) var faultAnalysis: FaultProximityReport?
    @Published private(set) var highVoltageProximity: HighVoltageProximityReport?
    @Published var highVoltageLines: [HighVoltageLine] = []
    @Published var highVoltageCrossings: [HighVoltageCrossing] = []
    @Published private(set) var dsiWaterReport: DSIWaterBasinReport?
    @Published private(set) var housingFactorsReport: HousingFactorsReport?
    @Published var locationAnalysisResult: LocationAnalysisResult?
    @Published var showingCachedGeoData = false
    /// Son başarılı analiz önbelleğinden gösteriliyor (çevrimdışı).
    @Published var showingOfflineAnalysisCache = false
    @Published var activeOverlays: Set<MapOverlayType> = Set(MapOverlayType.allCases)
    @Published private(set) var rentalYieldMarkers: [DistrictRentalYield] = []
    @Published private(set) var budgetMarkers: [DistrictRentalYield] = []
    @Published var budgetFilterEnabled = BudgetFilterStore.isEnabled
    @Published var budgetThresholdPerM2 = BudgetFilterStore.thresholdPerM2
    @Published var mapBaseStyle: MapBaseStyle = MapBaseStyle.loadSaved()
    @Published private(set) var geoLayerFeatures: [GeoLayerFeature] = []
    @Published private(set) var environmentProfile: RegionEnvironmentProfile?
    @Published private(set) var tkgmParcelLookup: TKGMParcelResult?
    @Published private(set) var priceEstimate: PriceEstimate?
    @Published private(set) var lokusScore: LokusScore?
    @Published private(set) var precipitationAlert: PrecipitationAlert?
    /// Kullanıcı haritaya dokundu / adres aradı — ilk GPS turu bu seçimi ezmesin.
    @Published private(set) var userOverrideActive = false
    /// Haritada anında aktif seçim var mı (API yanıtını beklemeden pini anında çizer).
    @Published private(set) var hasActiveSelection = false

    /// Seçilen nokta üzerinde gösterilecek etiket:
    /// Öncelik 1: TKGM Ada / Parsel (örn: "192/2")
    /// Öncelik 2: Mahalle/Köy adı
    var selectionParcelOrTitle: String? {
        if let tkgm = tkgmParcelLookup, !tkgm.adaNo.isEmpty, !tkgm.parselNo.isEmpty {
            return "\(tkgm.adaNo)/\(tkgm.parselNo)"
        }
        if let parcel = locationAnalysisResult?.parcel,
           let ada = parcel.ada, !ada.isEmpty,
           let parselNo = parcel.parsel, !parselNo.isEmpty {
            return "\(ada)/\(parselNo)"
        }
        if let name = selectedVillage?.name, !name.isEmpty, name != "—", name != "..." {
            return name
        }
        if isLoading {
            return "Seçiliyor..."
        }
        return hasActiveSelection ? "Konum Seçildi" : nil
    }

    // MARK: - Gölge & Işık Analizi
    /// Seçili mevsim (Yaz 21 Haz / Kış 21 Ara / Bahar Ekinoks). Varsayılan Bahar (Ekinoks).
    @Published var solarSeason: SolarSeason = .equinox
    /// Saat slider'ının değeri (0.0 – 23.99). Varsayılan öğlen.
    @Published var shadowHour: Double = 12.0
    /// Gerçekçi ana zemin gölge alanı poligonu (Umbra).
    @Published private(set) var shadowPolygon: [CLLocationCoordinate2D]?
    /// Yumuşak dış yarıgölge difüzyon alanı (Penumbra).
    @Published private(set) var softPenumbraPolygon: [CLLocationCoordinate2D]?
    /// Gerçekçi güneş aydınlatma huzmesi poligonu (aydınlık taraf).
    @Published private(set) var illuminationPolygon: [CLLocationCoordinate2D]?
    /// Gölge çizgisinin [başlangıç, bitiş] koordinatları. Gece veya güneş yoksa nil.
    @Published private(set) var shadowPolyline: [CLLocationCoordinate2D]?
    /// Güneşten parsele doğru uzanan ışık huzmesi hattı [güneşKonumu, hedefKonum].
    @Published private(set) var sunRayPolyline: [CLLocationCoordinate2D]?
    /// Harita üzerinde güneş ikonu konulacak koordinat (azimut yönü).
    @Published private(set) var sunPosition: CLLocationCoordinate2D?
    /// Güneş yüksekliği, cephe ve açı metrikleri.
    @Published private(set) var solarMetrics: SolarShadowCalculator.SolarMetrics?
    /// 3D Bina Yüksekliği Modu
    /// 3D Bina kütlesi mimari taban izdüşümü poligonu.
    @Published private(set) var buildingFootprintPolygon: [CLLocationCoordinate2D]?
    @Published var buildingHeightMode: BuildingHeightPreset = .standardApartment
    /// Topoğrafya / Yerşekli Modu
    @Published var terrainSlopeMode: TerrainSlopePreset = .flat

    /// Seçili Emlak Kategorisi (Arsa / Tarla vs. Konut)
    @Published var selectedCategory: PropertyCategory = .land

    // MARK: - TKGM Parsel Sınırı
    /// TKGM'den çekilen parsel poligon köşe koordinatları.
    @Published private(set) var parcelBoundary: [CLLocationCoordinate2D]?
    /// Parsel geometrisi arka planda yüklenirken true.
    @Published private(set) var isLoadingParcelBoundary = false

    private let geoService = GeoQueryService.shared
    private let geoLayerService = GeoLayerService.shared
    private var layerRefreshTask: Task<Void, Never>?

    private let settlementResolver = SettlementResolver()
    private let locationManager = LocationManager()
    private let dataLoader = DataLoader()
    private var cancellables = Set<AnyCancellable>()
    private var hasReceivedInitialLocation = false
    /// Programatik kamera hareketinden hemen sonra pan sanılmasın.
    private static let isoDateFormatter = ISO8601DateFormatter()
    private var ignoreFollowBreakUntil: Date?
    private var resolveTask: Task<Void, Never>?
    private var resolveGeneration = 0

    init() {
        locationManager.$currentLocation
            .compactMap { $0 }
            .sink { [weak self] coordinate in
                Task { @MainActor in
                    await self?.handleUserLocationUpdate(coordinate)
                }
            }
            .store(in: &cancellables)

        $activeOverlays
            .dropFirst()
            .sink { [weak self] _ in
                self?.refreshGeoLayers()
                self?.refreshRentalYieldMarkers()
                self?.refreshBudgetMarkers()
            }
            .store(in: &cancellables)

        $mapBaseStyle
            .dropFirst()
            .sink { style in
                style.save()
            }
            .store(in: &cancellables)

        // Ağır JSON decode işlemlerini scene-create sırasında Main Thread'i bloklamamak için arka plana al.
        Task { [weak self] in
            let loader = self?.dataLoader ?? DataLoader()
            let (loadedFaults, loadedHVLines, loadedHVCrossings) = await Task.detached(priority: .userInitiated) {
                let faults = (try? loader.loadFaultLines()) ?? []
                let hvLines = HighVoltageReferenceStore.lines
                let hvCrossings = HighVoltageReferenceStore.crossings
                return (faults, hvLines, hvCrossings)
            }.value

            guard let self else { return }
            self.faultLines = loadedFaults
            self.highVoltageLines = loadedHVLines
            self.highVoltageCrossings = loadedHVCrossings
            self.refreshBudgetMarkers()
        }

        // Uygulama açılışında son seçilen/analiz edilen konumu otomatik geri yükle (Persistence)
        if let cached = LastAnalysisCache.load() {
            let lastCoord = cached.coordinate
            lastTappedCoordinate = lastCoord
            userOverrideActive = true
            hasActiveSelection = true
            selectedVillage = cached.village
            nearestVillage = cached.village
            locationAnalysisResult = cached.geoResult

            resolvedSettlement = ResolvedSettlement(
                village: cached.village,
                provinceName: cached.provinceName,
                districtName: cached.districtName,
                settlementName: cached.settlementName,
                districtId: 0,
                provincePlate: 0,
                dataSource: .estimated,
                officialPopulation: nil,
                isNeighborhood: true,
                settlementApiId: nil
            )
            region = MKCoordinateRegion(
                center: lastCoord,
                span: MKCoordinateSpan(latitudeDelta: 0.05, longitudeDelta: 0.05)
            )
            mapPosition = .region(region)
            pins = [MapPin(coordinate: lastCoord, title: cached.settlementName)]

            Task { [weak self] in
                let ids: (Int, Int) = await Task.detached(priority: .utility) {
                    if let (province, district) = try? AdministrativeDataStore.shared.district(
                        provinceName: cached.provinceName,
                        districtName: cached.districtName
                    ) {
                        return (district.apiId, province.plateNumber)
                    }
                    return (0, 0)
                }.value
                guard let self, self.lastTappedCoordinate.latitude == lastCoord.latitude,
                      self.lastTappedCoordinate.longitude == lastCoord.longitude,
                      ids.0 != 0 || ids.1 != 0 else { return }
                self.resolvedSettlement = ResolvedSettlement(
                    village: cached.village,
                    provinceName: cached.provinceName,
                    districtName: cached.districtName,
                    settlementName: cached.settlementName,
                    districtId: ids.0,
                    provincePlate: ids.1,
                    dataSource: .estimated,
                    officialPopulation: nil,
                    isNeighborhood: true,
                    settlementApiId: nil
                )
            }
        }
    }

    /// Harita bbox değişince katmanları yeniden yükler; kullanıcı pan ederse GPS takibini bırakır.
    func updateVisibleRegion(_ newRegion: MKCoordinateRegion) {
        region = newRegion
        breakUserFollowIfPanned(to: newRegion)
        refreshGeoLayers()
        refreshRentalYieldMarkers()
        refreshBudgetMarkers()
    }

    /// Konum butonu / ilk tur dışında gezinirken GPS kamerayı geri çekmesin.
    private func breakUserFollowIfPanned(to newRegion: MKCoordinateRegion) {
        guard isFollowingUser, !userOverrideActive else { return }
        if let until = ignoreFollowBreakUntil, Date() < until { return }

        guard let user = userCoordinate else {
            isFollowingUser = false
            return
        }
        let latDiff = abs(newRegion.center.latitude - user.latitude)
        let lonDiff = abs(newRegion.center.longitude - user.longitude)
        // ~250 m — kullanıcının bilinçli kaydırması
        if latDiff > 0.0025 || lonDiff > 0.0025 {
            isFollowingUser = false
        }
    }

    func refreshGeoLayers() {
        layerRefreshTask?.cancel()
        let snapshotRegion = region
        let snapshotOverlays = activeOverlays
        layerRefreshTask = Task {
            let features = await geoLayerService.fetchLayers(
                region: snapshotRegion,
                active: snapshotOverlays
            )
            guard !Task.isCancelled else { return }
            geoLayerFeatures = features
        }
    }

    /// Konum izni ister ve ilk köy tespitini başlatır.
    func startLocationTracking() async {
        isLoading = true
        defer { isLoading = false }

        locationManager.requestPermission()
        locationManager.startUpdating()

        if locationManager.authorizationStatus == .denied
            || locationManager.authorizationStatus == .restricted {
            errorMessage = LokusError.locationDenied.errorDescription
        }
    }

    /// Haritada tek dokunuşla konum seçer (pin eklemez).
    func selectLocation(at coordinate: CLLocationCoordinate2D) {
        beginUserSelection(at: coordinate)
        enqueueResolve(for: coordinate, addPin: false, updateSelection: true)
    }

    /// Long press sonrası pin ekler ve köy tespiti yapar.
    func addPin(at coordinate: CLLocationCoordinate2D) {
        beginUserSelection(at: coordinate)
        enqueueResolve(for: coordinate, addPin: true, updateSelection: true)
    }

    /// Pin seçildiğinde bottom sheet için köyü ayarlar.
    func selectPin(_ pin: MapPin) {
        beginUserSelection(at: pin.coordinate)
        enqueueResolve(for: pin.coordinate, addPin: false, updateSelection: true)
    }

    /// Kullanıcı konumuna geri döner (bir kerelik; ardından serbest gezinme).
    func recenterToUser() async {
        userOverrideActive = false
        isFollowingUser = true
        ignoreFollowBreakUntil = Date().addingTimeInterval(1.0)
        pins = []
        selectedVillage = nil
        resolvedSettlement = nil

        switch locationManager.authorizationStatus {
        case .notDetermined:
            locationManager.requestPermission()
            return
        case .denied, .restricted:
            errorMessage = LokusError.locationDenied.errorDescription
            return
        case .authorizedAlways, .authorizedWhenInUse:
            locationManager.startUpdating()
        @unknown default:
            return
        }

        _ = await recenterToUserIfAvailable()
        locationManager.startUpdating()
    }

    /// Konum varsa analizi başlatır; yoksa `false` (sessiz — sabit şehir fallback yok).
    @discardableResult
    func recenterToUserIfAvailable() async -> Bool {
        // Kullanıcı haritada/arama ile seçim yaptıysa GPS turu ezmesin.
        if userOverrideActive {
            return selectedVillage != nil
        }

        switch locationManager.authorizationStatus {
        case .authorizedAlways, .authorizedWhenInUse:
            break
        default:
            return false
        }

        guard let coordinate = userCoordinate ?? locationManager.currentLocation else {
            locationManager.requestSingleLocation()
            locationManager.startUpdating()
            return false
        }

        applyUserCamera(to: coordinate, keepFollowing: false)
        await resolveVillage(for: coordinate, addPin: false, updateSelection: true)
        return selectedVillage != nil
    }

    /// GPS / konum butonu kamerasını uygular. `keepFollowing` false ise bir kerelik gider, gezinmeye engel olmaz.
    private func applyUserCamera(to coordinate: CLLocationCoordinate2D, keepFollowing: Bool) {
        ignoreFollowBreakUntil = Date().addingTimeInterval(1.0)
        isFollowingUser = keepFollowing
        region = MKCoordinateRegion(
            center: coordinate,
            span: MKCoordinateSpan(latitudeDelta: 0.05, longitudeDelta: 0.05)
        )
        mapPosition = .region(region)
    }

    /// Seçimi temizler ve alt paneli kapatır.
    func clearSelection() {
        cancelInFlightResolve()
        hasActiveSelection = false
        selectedVillage = nil
        resolvedSettlement = nil
        locationAnalysisResult = nil
        showingCachedGeoData = false
        showingOfflineAnalysisCache = false
        tkgmParcelLookup = nil
        environmentProfile = nil
        priceEstimate = nil
        lokusScore = nil
        precipitationAlert = nil
        faultAnalysis = nil
        highVoltageProximity = nil
        shadowPolyline = nil
        shadowPolygon = nil
        softPenumbraPolygon = nil
        sunRayPolyline = nil
        illuminationPolygon = nil
        sunPosition = nil
        solarMetrics = nil
        parcelBoundary = nil
        isLoadingParcelBoundary = false
        pins = []
        isLoading = false
    }

    private func beginUserSelection(at coordinate: CLLocationCoordinate2D) {
        userOverrideActive = true
        isFollowingUser = false
        locationManager.stopUpdating()
        lastTappedCoordinate = coordinate
        hasActiveSelection = true
        // Uçuştaki GPS/önceki çözümü hemen iptal et — stale Ankara uygulanmasın.
        cancelInFlightResolve()
        clearAnalysisPresentation(keepPins: false)
        hasActiveSelection = true
        isLoading = true
    }

    private func clearAnalysisPresentation(keepPins: Bool) {
        selectedVillage = nil
        resolvedSettlement = nil
        nearestVillage = nil
        locationAnalysisResult = nil
        showingCachedGeoData = false
        showingOfflineAnalysisCache = false
        tkgmParcelLookup = nil
        environmentProfile = nil
        priceEstimate = nil
        lokusScore = nil
        precipitationAlert = nil
        faultAnalysis = nil
        highVoltageProximity = nil
        nearestFault = nil
        shadowPolyline = nil
        shadowPolygon = nil
        softPenumbraPolygon = nil
        sunRayPolyline = nil
        illuminationPolygon = nil
        sunPosition = nil
        solarMetrics = nil
        parcelBoundary = nil
        isLoadingParcelBoundary = false
        if !keepPins {
            pins = []
        }
    }

    private func cancelInFlightResolve() {
        resolveGeneration += 1
        resolveTask?.cancel()
        resolveTask = nil
        settlementResolver.cancel()
    }

    /// Yeni çözümlemeyi kuyruğa alır; önceki uçuştaki sonucu yok sayar.
    private func enqueueResolve(
        for coordinate: CLLocationCoordinate2D,
        addPin: Bool,
        updateSelection: Bool
    ) {
        resolveGeneration += 1
        let generation = resolveGeneration
        resolveTask?.cancel()
        settlementResolver.cancel()
        resolveTask = Task { @MainActor in
            await self.performResolve(
                for: coordinate,
                addPin: addPin,
                updateSelection: updateSelection,
                generation: generation
            )
        }
    }

    private func isResolveCurrent(_ generation: Int) -> Bool {
        generation == resolveGeneration && !Task.isCancelled
    }

    private func registerMissingOfficialQueries(
        at coordinate: CLLocationCoordinate2D,
        settlement: ResolvedSettlement,
        geo: LocationAnalysisResult?
    ) {
        let log = OfficialQueryLogStore.shared
        if geo?.parcel == nil {
            log.recordPending(
                kind: .parcel,
                coordinate: coordinate,
                settlement: settlement,
                tkgm: tkgmParcelLookup
            )
        }
        if geo?.zoning == nil {
            log.recordPending(kind: .zoning, coordinate: coordinate, settlement: settlement)
        }
    }

    private func fetchGeoAnalysis(at coordinate: CLLocationCoordinate2D) async -> LocationAnalysisResult? {
        guard AppConfiguration.isGeoBackendConfigured else {
            // Backend yoksa yalnızca aynı yaklaşık konumdaki geo sonucunu kullan.
            if let nearby = LastAnalysisCache.loadNearby(coordinate: coordinate)?.geoResult {
                showingCachedGeoData = true
                showingOfflineAnalysisCache = true
                return await enrichWithLocalPOI(nearby, coordinate: coordinate)
            }
            return nil
        }

        do {
            showingCachedGeoData = false
            showingOfflineAnalysisCache = false
            var result = try await geoService.queryLocation(
                lat: coordinate.latitude,
                lng: coordinate.longitude
            )
            result = await enrichWithLocalPOI(result, coordinate: coordinate)
            return result
        } catch {
            if let cached = await geoService.cachedResult(for: coordinate) {
                showingCachedGeoData = true
                return await enrichWithLocalPOI(cached, coordinate: coordinate)
            }
            // Uzak konumun son analizini buraya taşıma — yanlış fiyat/parsel hissi yaratır.
            if let nearby = LastAnalysisCache.loadNearby(coordinate: coordinate)?.geoResult {
                showingCachedGeoData = true
                showingOfflineAnalysisCache = true
                return await enrichWithLocalPOI(nearby, coordinate: coordinate)
            }
            return nil
        }
    }

    private func enrichWithPublicFacilities(
        _ result: LocationAnalysisResult,
        coordinate: CLLocationCoordinate2D,
        provinceName: String?,
        districtName: String?
    ) -> LocationAnalysisResult {
        let report = PublicFacilityProximityAnalyzer.analyze(
            at: coordinate,
            provinceName: provinceName,
            districtName: districtName
        )
        let mergedPOI = PublicFacilityProximityAnalyzer.mergePOI(existing: result.poi, report: report)
        guard report != nil else { return result }

        return LocationAnalysisResult(
            parcel: result.parcel,
            zoning: result.zoning,
            infrastructure: result.infrastructure,
            poi: mergedPOI,
            dataSources: result.dataSources,
            cached: result.cached
        )
    }

    private func enrichWithLocalPOI(
        _ result: LocationAnalysisResult,
        coordinate: CLLocationCoordinate2D
    ) async -> LocationAnalysisResult {
        let poi = result.poi
        let hasPOI = !poi.okullar.isEmpty || !poi.hastaneler.isEmpty
            || !poi.marketler.isEmpty || !poi.parklar.isEmpty || !poi.duraklar.isEmpty
        guard !hasPOI else { return result }

        let localPOI = await POISearchService.searchNearby(coordinate: coordinate)
        let hasLocal = !localPOI.okullar.isEmpty || !localPOI.hastaneler.isEmpty
            || !localPOI.marketler.isEmpty || !localPOI.parklar.isEmpty || !localPOI.duraklar.isEmpty
        guard hasLocal else { return result }

        var sources = result.dataSources
        sources.append(
            GeoDataSource(
                katman: "poi",
                kaynak: "Apple MapKit (yerel)",
                guncellemeTarihi: Self.isoDateFormatter.string(from: Date()).prefix(10).description,
                lisans: "Apple Maps"
            )
        )

        return LocationAnalysisResult(
            parcel: result.parcel,
            zoning: result.zoning,
            infrastructure: result.infrastructure,
            poi: localPOI,
            dataSources: sources,
            cached: result.cached
        )
    }

    /// CLGeocoder + idari indeks + TurkiyeAPI ile yerleşim tespiti yapar.
    func resolveVillage(
        for coordinate: CLLocationCoordinate2D,
        addPin: Bool,
        updateSelection: Bool
    ) async {
        if updateSelection {
            lastTappedCoordinate = coordinate
        }
        enqueueResolve(for: coordinate, addPin: addPin, updateSelection: updateSelection)
        await resolveTask?.value
    }

    private func performResolve(
        for coordinate: CLLocationCoordinate2D,
        addPin: Bool,
        updateSelection: Bool,
        generation: Int
    ) async {
        guard isResolveCurrent(generation) else { return }

        isLoading = true
        errorMessage = nil
        defer {
            if generation == resolveGeneration {
                isLoading = false
            }
        }

        if updateSelection {
            // Yarım detay sheet altta kalırken pin üst yarıda görünsün.
            focusCoordinateAboveSheet(coordinate)
        }

        refreshGeoLayers()

        do {
            async let resolvedTask = settlementResolver.resolve(at: coordinate)
            async let geoTask: LocationAnalysisResult? = fetchGeoAnalysis(at: coordinate)
            async let tkgmTask = fetchTKGMParcel(at: coordinate)

            let resolved = try await resolvedTask
            guard isResolveCurrent(generation) else { return }

            // Yerel yerleşim ve fay verisini hemen yayınla; Render soğuk başlangıcı UI'ı kilitlemesin.
            resolvedSettlement = updateSelection ? resolved : resolvedSettlement
            nearestVillage = resolved.village
            if updateSelection {
                selectedVillage = resolved.village
                lastTappedCoordinate = coordinate
            }
            assessFaultDistance(at: coordinate)

            let geoRaw = await geoTask
            guard isResolveCurrent(generation) else { return }

            var geoResult = geoRaw
            if let geo = geoResult {
                geoResult = enrichWithPublicFacilities(
                    geo,
                    coordinate: coordinate,
                    provinceName: resolved.provinceName,
                    districtName: resolved.districtName
                )

                // Karasal yerleşimde deniz imarı çelişkisini temizle (Tarım / Kırsal Alan modeline dönüştür)
                if let zoning = geoResult?.zoning {
                    let isSeaConflict = (zoning.yapilasmaTuru?.localizedCaseInsensitiveContains("deniz") == true)
                        || (zoning.planNotu?.localizedCaseInsensitiveContains("deniz") == true)
                    if isSeaConflict {
                        let fallbackZoning = resolved.village.zoning
                        let sanitizedZoning = GeoZoningInfo(
                            planNotu: "1/25.000 Çevre Düzeni Planı Kapsamında — Tarım / Kırsal Yerleşim Alanı (Resmi imar çapı için belediyeye başvurunuz)",
                            taks: fallbackZoning.taks,
                            kaks: fallbackZoning.kaks,
                            yapilasmaTuru: "Tarım / Kırsal Alan",
                            maxKat: fallbackZoning.maxFloors,
                            sonGuncelleme: Self.isoDateFormatter.string(from: Date()),
                            confidenceLevel: .medium
                        )
                        geoResult = LocationAnalysisResult(
                            parcel: geoResult?.parcel,
                            zoning: sanitizedZoning,
                            infrastructure: geoResult?.infrastructure ?? geo.infrastructure,
                            poi: geoResult?.poi ?? geo.poi,
                            dataSources: geoResult?.dataSources ?? geo.dataSources,
                            cached: geoResult?.cached
                        )
                    }
                }
            }
            let tkgm = await tkgmTask
            guard isResolveCurrent(generation) else { return }

            locationAnalysisResult = geoResult
            tkgmParcelLookup = tkgm

            // Parsel sınır geometrisini arka planda çek — ana analiz akışını bloklamaz.
            let capturedCoordinate = coordinate
            if let tkgm {
                Task { @MainActor in
                    await self.fetchParcelBoundary(at: capturedCoordinate, tkgm: tkgm, generation: generation)
                }
            }

            registerMissingOfficialQueries(
                at: coordinate,
                settlement: resolved,
                geo: locationAnalysisResult
            )

            let mergedVillage = villageWithAlignedInfrastructure(
                resolved.village,
                geo: locationAnalysisResult
            )

            resolvedSettlement = updateSelection ? resolved : resolvedSettlement
            nearestVillage = mergedVillage
            if updateSelection {
                selectedVillage = mergedVillage
                lastTappedCoordinate = coordinate
            }

            assessFaultDistance(at: coordinate)

            async let weatherTask = WeatherService.shared.currentWeather(at: coordinate)
            async let climateNormalsTask = WeatherService.shared.climateNormals(at: coordinate)
            async let precipitationTask = WeatherService.shared.precipitationAlert(at: coordinate)

            let infraForAnalysis = locationAnalysisResult.map(\.infrastructure)
                ?? GeoInfrastructureData(from: mergedVillage.infrastructure)

            var profile = EnvironmentAnalysisService.analyze(
                coordinate: coordinate,
                provinceName: resolved.provinceName,
                districtName: resolved.districtName,
                poi: locationAnalysisResult?.poi,
                infrastructure: infraForAnalysis
            )

            let weather = await weatherTask
            guard isResolveCurrent(generation) else { return }
            let climateNormals = await climateNormalsTask
            guard isResolveCurrent(generation) else { return }
            let precipitationAlert = await precipitationTask
            guard isResolveCurrent(generation) else { return }

            if let weather {
                profile = profile.with(currentWeather: weather)
            }
            if let precipitationAlert {
                profile = profile.with(precipitationAlert: precipitationAlert)
            }
            self.precipitationAlert = precipitationAlert

            if let index = try? AdministrativeDataStore.shared.loadIndex(),
               let province = index.provinces.first(where: { $0.plateNumber == resolved.provincePlate }),
               let district = province.districts.first(where: { $0.apiId == resolved.districtId }) {
                await TCMBReferenceStore.shared.refreshIfNeeded(plate: resolved.provincePlate)
                guard isResolveCurrent(generation) else { return }
                priceEstimate = RegionEstimator.priceEstimate(
                    at: coordinate,
                    settlementName: resolved.settlementName,
                    district: district,
                    province: province,
                    population: resolved.officialPopulation,
                    isSettlementNeighborhood: resolved.isNeighborhood,
                    settlementApiId: resolved.settlementApiId
                )
            }

            let verification = DataVerificationService.verifyLocation(
                coordinate: coordinate,
                provinceName: resolved.provinceName,
                districtName: resolved.districtName,
                village: mergedVillage,
                settlement: resolved,
                nearestFaultKm: nearestFault?.distanceKm,
                weather: weather,
                climateNormals: climateNormals
            )
            profile = profile.with(verification: verification)

            let urbanKm = profile.terrainProximityFeatures
                .first(where: { $0.category == .urbanCenter })?.distanceKm
            if let hv = HighVoltageProximityAnalyzer.analyze(at: coordinate) {
                highVoltageProximity = hv
                var terrain = profile.terrainProximityFeatures
                terrain.append(HighVoltageProximityAnalyzer.terrainFeature(from: hv))
                profile = profile.with(terrainProximityFeatures: terrain)
            } else {
                highVoltageProximity = nil
            }
            dsiWaterReport = DSIWaterBasinService.analyze(at: coordinate)
            housingFactorsReport = HousingIntelligenceEngine.analyze(
                coordinate: coordinate,
                settlement: resolved,
                village: mergedVillage,
                geo: locationAnalysisResult,
                priceEstimate: priceEstimate
            )

            let purchaseFactors = PurchaseDecisionInsightsService.build(
                geographic: profile.geographicProximity,
                infrastructure: mergedVillage.infrastructure,
                poi: locationAnalysisResult?.poi,
                priceEstimate: priceEstimate,
                zoning: mergedVillage.zoning,
                nearestFaultKm: nearestFault?.distanceKm,
                climate: profile.climate,
                urbanDistanceKm: urbanKm,
                publicFacilities: profile.publicFacilities,
                terrainFeatures: profile.terrainProximityFeatures
            )
            profile = profile.with(purchaseDecisionFactors: purchaseFactors)

            guard isResolveCurrent(generation) else { return }

            environmentProfile = profile

            lokusScore = LokusScoreService.compute(
                priceEstimate: priceEstimate,
                verification: verification,
                infrastructure: mergedVillage.infrastructure,
                nearestFaultKm: nearestFault?.distanceKm,
                geographic: profile.geographicProximity,
                terrainFeatures: profile.terrainProximityFeatures
            )

            AppGroupManager.shared.saveLastViewedRegion(
                name: resolved.settlementName,
                district: resolved.districtName,
                province: resolved.provinceName,
                housePrice: priceEstimate?.housePricePerM2 ?? resolved.village.housePricePerM2,
                coordinate: coordinate,
                lokusScore: lokusScore?.total,
                lokusGrade: lokusScore?.grade
            )

            RecentLocationsStore.shared.record(
                name: resolved.settlementName,
                districtName: resolved.districtName,
                provinceName: resolved.provinceName,
                coordinate: coordinate
            )

            LastAnalysisCache.save(
                CachedLocationAnalysis(
                    latitude: coordinate.latitude,
                    longitude: coordinate.longitude,
                    settlementName: resolved.settlementName,
                    districtName: resolved.districtName,
                    provinceName: resolved.provinceName,
                    village: mergedVillage,
                    geoResult: locationAnalysisResult,
                    housePricePerM2: priceEstimate?.housePricePerM2,
                    lokusScoreTotal: lokusScore?.total,
                    lokusGrade: lokusScore?.grade,
                    nearestFaultKm: nearestFault?.distanceKm,
                    savedAt: Date()
                )
            )
            showingOfflineAnalysisCache = false

            if addPin {
                let pin = MapPin(coordinate: coordinate, title: resolved.settlementName)
                pins = [pin]
            }
            // Detay Keşfet haritasında yarım sheet olarak kalır; Fizibiliteye yalnızca kullanıcı aktarır.
        } catch is CancellationError {
            // Yeni dokunuş iptal etti — UI’yi eski/yanlış sonuçla doldurma.
        } catch let error as LokusError {
            guard isResolveCurrent(generation) else { return }
            if applyOfflineCacheIfPossible(at: coordinate, updateSelection: updateSelection, addPin: addPin) {
                return
            }
            errorMessage = error.errorDescription
        } catch {
            guard isResolveCurrent(generation) else { return }
            if applyOfflineCacheIfPossible(at: coordinate, updateSelection: updateSelection, addPin: addPin) {
                return
            }
            errorMessage = LokusError.geocodingFailed.errorDescription
        }
    }

    /// Ağ/çözümleme hatasında yalnızca aynı yaklaşık konumdaki son analizi geri yükler.
    /// Uzak konumun `LastAnalysisCache.load()` sonucunu asla kullanma — yanlış fiyat gösterir.
    @discardableResult
    private func applyOfflineCacheIfPossible(
        at coordinate: CLLocationCoordinate2D,
        updateSelection: Bool,
        addPin: Bool
    ) -> Bool {
        guard let cached = LastAnalysisCache.loadNearby(coordinate: coordinate) else { return false }

        showingCachedGeoData = true
        showingOfflineAnalysisCache = true
        locationAnalysisResult = cached.geoResult
        let village = cached.village
        nearestVillage = village

        var districtId = 0
        var provincePlate = 0
        if let (province, district) = try? AdministrativeDataStore.shared.district(
            provinceName: cached.provinceName,
            districtName: cached.districtName
        ) {
            districtId = district.apiId
            provincePlate = province.plateNumber
            priceEstimate = RegionEstimator.priceEstimate(
                at: cached.coordinate,
                settlementName: cached.settlementName,
                district: district,
                province: province,
                isSettlementNeighborhood: true
            )
        } else {
            priceEstimate = nil
        }

        if updateSelection {
            selectedVillage = village
            lastTappedCoordinate = cached.coordinate
            resolvedSettlement = ResolvedSettlement(
                village: village,
                provinceName: cached.provinceName,
                districtName: cached.districtName,
                settlementName: cached.settlementName,
                districtId: districtId,
                provincePlate: provincePlate,
                dataSource: .estimated,
                officialPopulation: nil,
                isNeighborhood: true,
                settlementApiId: nil
            )
        }
        if let total = cached.lokusScoreTotal, let grade = cached.lokusGrade {
            lokusScore = LokusScore(total: total, grade: grade, components: [])
        }
        if addPin {
            pins = [MapPin(coordinate: cached.coordinate, title: cached.settlementName)]
        }
        focusCoordinateAboveSheet(cached.coordinate)
        return true
    }

    private func handleUserLocationUpdate(_ coordinate: CLLocationCoordinate2D) async {
        userCoordinate = coordinate

        guard isFollowingUser else { return }
        // Kullanıcı haritaya dokunduktan / pan ettikten sonra GPS kamerayı ezmesin.
        guard !userOverrideActive else { return }

        // Bir kerelik kamera: sürekli GPS güncellemesi gezinirken konuma çekmesin.
        applyUserCamera(to: coordinate, keepFollowing: false)

        if !hasReceivedInitialLocation {
            hasReceivedInitialLocation = true
            await resolveVillage(for: coordinate, addPin: false, updateSelection: true)
        }
    }

    /// Altyapı grid'i ile POI/çevre analizi çelişmesin diye toplu taşıma bayrağını hizalar.
    private func villageWithAlignedInfrastructure(
        _ village: Village,
        geo: LocationAnalysisResult?
    ) -> Village {
        var infra = village.infrastructure

        if let geo {
            let geoInfra = geo.infrastructure.asInfrastructure
            infra = Infrastructure(
                electricity: geoInfra.electricity || infra.electricity,
                water: geoInfra.water || infra.water,
                naturalGas: geoInfra.naturalGas || infra.naturalGas,
                road: geoInfra.road || infra.road,
                internet: geoInfra.internet || infra.internet,
                publicTransport: geoInfra.publicTransport || infra.publicTransport,
                fiber: geoInfra.fiber || infra.fiber
            )
        }

        let transitNearby = geo?.poi.duraklar.contains { $0.distanceM <= 400 } == true
        if transitNearby && !infra.publicTransport {
            let urbanTransit = infra.naturalGas || infra.fiber || (geo?.poi.marketler.isEmpty == false)
            if !urbanTransit {
                // Kırsal alanda tek durak kaydı altyapıyı değiştirmesin; POI satırı da gizlenecek.
            } else {
                infra = Infrastructure(
                    electricity: infra.electricity,
                    water: infra.water,
                    naturalGas: infra.naturalGas,
                    road: infra.road,
                    internet: infra.internet,
                    publicTransport: true,
                    fiber: infra.fiber
                )
            }
        }

        guard infra != village.infrastructure else { return village }
        return Village(
            name: village.name,
            housePricePerM2: village.housePricePerM2,
            landPricePerM2: village.landPricePerM2,
            zoning: village.zoning,
            infrastructure: infra,
            notes: village.notes
        )
    }

    func handlePendingCoordinate(_ coordinate: CLLocationCoordinate2D) async {
        beginUserSelection(at: coordinate)
        await resolveVillage(for: coordinate, addPin: true, updateSelection: true)
    }

    private func assessFaultDistance(at coordinate: CLLocationCoordinate2D) {
        faultAnalysis = FaultProximityReport.analyze(at: coordinate, faults: faultLines)
        if let report = faultAnalysis {
            nearestFault = (report.primary.fault, report.primary.distanceKm)
        } else {
            nearestFault = nil
        }
    }

    private func fetchTKGMParcel(at coordinate: CLLocationCoordinate2D) async -> TKGMParcelResult? {
        if let cached = TKGMParcelCache.get(for: coordinate) {
            return cached
        }

        if let direct = await TKGMParcelService.shared.lookup(at: coordinate) {
            TKGMParcelCache.set(direct, for: coordinate)
            return direct
        }

        return nil
    }

    private static func parseTKGM(from json: [String: Any]) -> TKGMParcelResult? {
        let props = json["properties"] as? [String: Any] ?? json
        guard let mahalleId = props["mahalleId"] as? Int,
              let ada = props["adaNo"] as? String,
              let parsel = props["parselNo"] as? String,
              let ilAd = props["ilAd"] as? String,
              let ilceAd = props["ilceAd"] as? String,
              let mahalleAd = props["mahalleAd"] as? String else {
            return nil
        }
        return TKGMParcelResult(
            ilAd: ilAd,
            ilceAd: ilceAd,
            mahalleAd: mahalleAd,
            mahalleId: mahalleId,
            adaNo: ada,
            parselNo: parsel,
            alan: props["alan"] as? String,
            nitelik: props["nitelik"] as? String,
            ozet: props["ozet"] as? String
        )
    }

    func refreshRentalYieldMarkers() {
        guard activeOverlays.contains(.rentalYield) else {
            rentalYieldMarkers = []
            return
        }
        let span = region.span
        let center = region.center
        let minLat = center.latitude - span.latitudeDelta / 2
        let maxLat = center.latitude + span.latitudeDelta / 2
        let minLng = center.longitude - span.longitudeDelta / 2
        let maxLng = center.longitude + span.longitudeDelta / 2

        rentalYieldMarkers = RentalYieldAnalyzer.districtYields().filter { marker in
            marker.coordinate.latitude >= minLat && marker.coordinate.latitude <= maxLat
                && marker.coordinate.longitude >= minLng && marker.coordinate.longitude <= maxLng
        }
    }

    func setBudgetFilter(enabled: Bool, threshold: Double? = nil) {
        budgetFilterEnabled = enabled
        BudgetFilterStore.isEnabled = enabled
        if let threshold {
            budgetThresholdPerM2 = threshold
            BudgetFilterStore.thresholdPerM2 = threshold
        }
        refreshBudgetMarkers()
    }

    func refreshBudgetMarkers() {
        guard budgetFilterEnabled else {
            budgetMarkers = []
            return
        }
        let threshold = budgetThresholdPerM2
        let span = region.span
        let center = region.center
        let minLat = center.latitude - span.latitudeDelta / 2
        let maxLat = center.latitude + span.latitudeDelta / 2
        let minLng = center.longitude - span.longitudeDelta / 2
        let maxLng = center.longitude + span.longitudeDelta / 2

        budgetMarkers = RentalYieldAnalyzer.districtYields().filter { marker in
            marker.housePricePerM2 > 0
                && marker.housePricePerM2 <= threshold
                && marker.coordinate.latitude >= minLat && marker.coordinate.latitude <= maxLat
                && marker.coordinate.longitude >= minLng && marker.coordinate.longitude <= maxLng
        }
    }

    // MARK: - Kuş Bakışı Dalış (Diving In / Fly-In) Kamera Animasyonu

    /// Kuş Bakışı Dalış (Diving In / Fly-In) animasyonu.
    /// Doğrudan tepe noktasından aşağıya doğru inen sinematik 3D drone kamera hareketi uygular.
    /// Hedef merkez tam olarak dokunulan koordinattır (kayma yapmaz).
    func diveInCamera(
        to coordinate: CLLocationCoordinate2D,
        distance: Double = 420,
        pitch: Double = 48,
        heading: Double = 0,
        animated: Bool = true
    ) {
        let camera = MapCamera(
            centerCoordinate: coordinate,
            distance: distance,
            heading: heading,
            pitch: pitch
        )

        if animated {
            withAnimation(.spring(response: 1.1, dampingFraction: 0.84)) {
                mapPosition = .camera(camera)
            }
        } else {
            mapPosition = .camera(camera)
        }
    }

    /// Seçilen noktayı ekranın tam ortasına odaklar (ofset/kayma olmadan).
    func focusCoordinateAboveSheet(_ coordinate: CLLocationCoordinate2D) {
        diveInCamera(to: coordinate, distance: 380, pitch: 45, animated: true)
    }

    // MARK: - Gölge & Işık Analizi (Yaz / Kış / Bahar Desteği)

    /// Mevsim seçimini değiştirir ve analizi günceller.
    func setBuildingHeightMode(_ mode: BuildingHeightPreset) {
        buildingHeightMode = mode
        updateShadow(hour: shadowHour)
    }

    func setTerrainSlopeMode(_ mode: TerrainSlopePreset) {
        terrainSlopeMode = mode
        updateShadow(hour: shadowHour)
    }

    func setSolarSeason(_ season: SolarSeason) {
        solarSeason = season
        updateShadow(hour: shadowHour)
    }

    /// Slider değeri veya mevsim değiştiğinde çağrılır.
    /// Seçili mevsimin astronomik referans tarihi üzerinden gerçekçi aydınlatma ve gölge alanlarını hesaplar.
    func updateShadow(hour: Double) {
        shadowHour = hour
        let coordinate = lastTappedCoordinate
        guard hasActiveSelection || selectedVillage != nil else {
            shadowPolyline = nil
            shadowPolygon = nil
            softPenumbraPolygon = nil
            sunRayPolyline = nil
            illuminationPolygon = nil
            sunPosition = nil
            solarMetrics = nil
            buildingFootprintPolygon = nil
            return
        }

        // Seçilen mevsime (Yaz 21 Haz / Kış 21 Ara / Bahar 21 Mar) göre referans tarih
        let targetDate = solarSeason.targetDate(hour: hour)

        if let metrics = SolarShadowCalculator.solarMetrics(
            at: coordinate,
            date: targetDate,
            season: solarSeason,
            referenceBuildingHeightMeters: buildingHeightMode.heightMeters,
            terrainSlopeDegrees: terrainSlopeMode.slopeDegrees,
            terrainAspectDegrees: terrainSlopeMode.aspectDegrees
        ) {
            solarMetrics = metrics

            // 1. Gerçekçi 3D Bina Zemin Gölgesi (3D Extruded Umbra)
            let shadowEnd = SolarShadowCalculator.shadowEndPoint(
                origin: coordinate,
                azimuthDegrees: metrics.azimuth,
                lengthMeters: metrics.shadowLengthMeters
            )
            shadowPolyline = [coordinate, shadowEnd]
            shadowPolygon = SolarShadowCalculator.building3DShadowCone(
                origin: coordinate,
                azimuthDegrees: metrics.azimuth,
                lengthMeters: metrics.shadowLengthMeters,
                buildingWidthMeters: max(18.0, buildingHeightMode.heightMeters * 1.15),
                buildingDepthMeters: max(16.0, buildingHeightMode.heightMeters * 0.95)
            )

            // 2. Yumuşak Yarıgölge Difüzyon Katmanı (Penumbra)
            softPenumbraPolygon = SolarShadowCalculator.softPenumbraCone(
                origin: coordinate,
                azimuthDegrees: metrics.azimuth,
                lengthMeters: metrics.shadowLengthMeters,
                baseWidthMeters: 30.0
            )

            // 3. Güneşin Konumu (Güneşin olduğu yön: azimuth)
            let sunDistance = max(260.0, min(metrics.shadowLengthMeters * 0.85, 400.0))
            let sunPos = SolarShadowCalculator.shadowEndPoint(
                origin: coordinate,
                azimuthDegrees: (metrics.azimuth + 180).truncatingRemainder(dividingBy: 360),
                lengthMeters: sunDistance
            )
            sunPosition = sunPos

            // 4. Gerçekçi Güneş Işığı Aydınlatma Konisi
            sunRayPolyline = [sunPos, coordinate]
            illuminationPolygon = SolarShadowCalculator.illuminationCone(
                sunPosition: sunPos,
                target: coordinate,
                beamWidthMeters: 34.0
            )

            // 5. 3D Bina Mimari Taban İzdüşümü
            buildingFootprintPolygon = SolarShadowCalculator.buildingFootprintPolygon(
                origin: coordinate,
                azimuthDegrees: metrics.azimuth,
                widthMeters: max(18.0, buildingHeightMode.heightMeters * 1.15),
                depthMeters: max(16.0, buildingHeightMode.heightMeters * 0.95)
            )
        } else {
            // Güneş ufkun altında (gece/alacakaranlık)
            shadowPolyline = nil
            shadowPolygon = nil
            softPenumbraPolygon = nil
            sunRayPolyline = nil
            illuminationPolygon = nil
            sunPosition = nil
            solarMetrics = nil
            buildingFootprintPolygon = nil
        }
    }

    // MARK: - TKGM Parsel Geometrisi

    /// TKGM parsel sınır geometrisini koordinat üzerinden çeker.
    /// Zaten çalışan koordinat-tabanlı TKGM endpoint'i kullanır (ada/parsel/mahalleId bağımlı değil).
    /// Başarılı olursa `parcelBoundary` set edilir ve haritada 3D sinematik dalış (dive-in) yapılır.
    private func fetchParcelBoundary(
        at coordinate: CLLocationCoordinate2D,
        tkgm: TKGMParcelResult,
        generation: Int
    ) async {
        guard isResolveCurrent(generation) else { return }
        isLoadingParcelBoundary = true
        defer {
            if generation == resolveGeneration {
                isLoadingParcelBoundary = false
            }
        }

        // Önce koordinat-tabanlı endpoint'ten geometry'yi dene (zaten çalışıyor)
        let coords = await TKGMParcelGeometryService.shared.fetchGeometry(
            at: coordinate,
            fallbackParcel: tkgm
        )
        guard isResolveCurrent(generation) else { return }

        if let coords, coords.count >= 3 {
            parcelBoundary = coords
            // Kısa gecikme: önce sheet odak animasyonu yumuşasın, ardından parsele 3D dalış uygula
            try? await Task.sleep(nanoseconds: 350_000_000) // 0.35 sn
            guard isResolveCurrent(generation) else { return }
            zoomToParcelBounds(coords)
        }
        // Başarısız olursa sessizce geç (parcelBoundary = nil kalır)
    }

    /// Parsel poligonunun tüm köşelerini içeren alana tepe noktasından sinematik kuş bakışı dalış (diving in) yapar.
    private func zoomToParcelBounds(_ coords: [CLLocationCoordinate2D]) {
        guard !coords.isEmpty else { return }

        // Poligon sınırlayıcı sınırlarını ve merkezini hesapla
        var minLat = coords[0].latitude
        var maxLat = coords[0].latitude
        var minLng = coords[0].longitude
        var maxLng = coords[0].longitude

        for c in coords {
            minLat = min(minLat, c.latitude)
            maxLat = max(maxLat, c.latitude)
            minLng = min(minLng, c.longitude)
            maxLng = max(maxLng, c.longitude)
        }

        let center = CLLocationCoordinate2D(
            latitude: (minLat + maxLat) / 2.0,
            longitude: (minLng + maxLng) / 2.0
        )

        let latSpanMeters = (maxLat - minLat) * 111_000
        let lngSpanMeters = (maxLng - minLng) * 111_000 * cos(center.latitude * .pi / 180)
        let maxDimension = max(latSpanMeters, lngSpanMeters, 35.0)

        // Parselin gerçek büyüklüğüne göre ideal drone irtifası (240m ile 750m arası sinematik yakınlık)
        let targetDistance = max(250.0, min(maxDimension * 3.0, 750.0))

        diveInCamera(to: center, distance: targetDistance, pitch: 50, animated: true)
    }

}

