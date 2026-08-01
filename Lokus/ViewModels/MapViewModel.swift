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
    @Published var locationAnalysisResult: LocationAnalysisResult?
    @Published var showingCachedGeoData = false
    @Published var activeOverlays: Set<MapOverlayType> = Set(MapOverlayType.allCases)
    @Published private(set) var rentalYieldMarkers: [DistrictRentalYield] = []
    @Published var mapBaseStyle: MapBaseStyle = MapBaseStyle.loadSaved()
    @Published private(set) var geoLayerFeatures: [GeoLayerFeature] = []
    @Published private(set) var environmentProfile: RegionEnvironmentProfile?
    @Published private(set) var tkgmParcelLookup: TKGMParcelResult?
    @Published private(set) var priceEstimate: PriceEstimate?
    @Published private(set) var lokusScore: LokusScore?
    @Published private(set) var precipitationAlert: PrecipitationAlert?

    private let geoService = GeoQueryService.shared
    private let geoLayerService = GeoLayerService.shared
    private var layerRefreshTask: Task<Void, Never>?

    private let settlementResolver = SettlementResolver()
    private let locationManager = LocationManager()
    private let dataLoader = DataLoader()
    private var cancellables = Set<AnyCancellable>()
    private var hasReceivedInitialLocation = false

    init() {
        faultLines = (try? dataLoader.loadFaultLines()) ?? []
        highVoltageLines = HighVoltageReferenceStore.lines
        highVoltageCrossings = HighVoltageReferenceStore.crossings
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
            }
            .store(in: &cancellables)

        $mapBaseStyle
            .dropFirst()
            .sink { style in
                style.save()
            }
            .store(in: &cancellables)
    }

    /// Harita bbox değişince katmanları yeniden yükler.
    func updateVisibleRegion(_ newRegion: MKCoordinateRegion) {
        region = newRegion
        refreshGeoLayers()
        refreshRentalYieldMarkers()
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
        isFollowingUser = false
        locationManager.stopUpdating()
        lastTappedCoordinate = coordinate
        Task {
            await resolveVillage(for: coordinate, addPin: false, updateSelection: true)
        }
    }

    /// Long press sonrası pin ekler ve köy tespiti yapar.
    func addPin(at coordinate: CLLocationCoordinate2D) {
        isFollowingUser = false
        locationManager.stopUpdating()
        lastTappedCoordinate = coordinate
        Task {
            await resolveVillage(for: coordinate, addPin: true, updateSelection: true)
        }
    }

    /// Pin seçildiğinde bottom sheet için köyü ayarlar.
    func selectPin(_ pin: MapPin) {
        isFollowingUser = false
        locationManager.stopUpdating()
        Task {
            await resolveVillage(for: pin.coordinate, addPin: false, updateSelection: true)
        }
    }

    /// Kullanıcı konumuna geri döner.
    func recenterToUser() async {
        isFollowingUser = true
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

        if let coordinate = userCoordinate ?? locationManager.currentLocation {
            region = MKCoordinateRegion(
                center: coordinate,
                span: MKCoordinateSpan(latitudeDelta: 0.05, longitudeDelta: 0.05)
            )
            mapPosition = .region(region)
            await resolveVillage(for: coordinate, addPin: false, updateSelection: true)
        }

        locationManager.startUpdating()
    }

    /// Seçimi temizler ve alt paneli kapatır.
    func clearSelection() {
        selectedVillage = nil
        resolvedSettlement = nil
        locationAnalysisResult = nil
        showingCachedGeoData = false
        tkgmParcelLookup = nil
        environmentProfile = nil
        priceEstimate = nil
        lokusScore = nil
        precipitationAlert = nil
        faultAnalysis = nil
        highVoltageProximity = nil
        pins = []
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
        guard AppConfiguration.isGeoBackendConfigured else { return nil }

        do {
            showingCachedGeoData = false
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
                guncellemeTarihi: ISO8601DateFormatter().string(from: Date()).prefix(10).description,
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
        isLoading = true
        errorMessage = nil
        defer { isLoading = false }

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
            locationAnalysisResult = await geoTask
            if let geo = locationAnalysisResult {
                locationAnalysisResult = enrichWithPublicFacilities(
                    geo,
                    coordinate: coordinate,
                    provinceName: resolved.provinceName,
                    districtName: resolved.districtName
                )
            }
            tkgmParcelLookup = await tkgmTask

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
            let climateNormals = await climateNormalsTask
            let precipitationAlert = await precipitationTask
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
                priceEstimate = RegionEstimator.priceEstimate(
                    at: coordinate,
                    settlementName: resolved.settlementName,
                    district: district,
                    province: province,
                    population: resolved.officialPopulation,
                    isSettlementNeighborhood: resolved.isNeighborhood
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
                housePrice: resolved.village.housePricePerM2,
                coordinate: coordinate
            )

            if addPin {
                let pin = MapPin(coordinate: coordinate, title: resolved.settlementName)
                pins = [pin]
            }
            // Detay Keşfet haritasında yarım sheet olarak kalır; Fizibiliteye yalnızca kullanıcı aktarır.
        } catch let error as LokusError {
            errorMessage = error.errorDescription
        } catch {
            errorMessage = LokusError.geocodingFailed.errorDescription
        }
    }

    private func handleUserLocationUpdate(_ coordinate: CLLocationCoordinate2D) async {
        userCoordinate = coordinate

        guard isFollowingUser else { return }

        region = MKCoordinateRegion(
            center: coordinate,
            span: MKCoordinateSpan(latitudeDelta: 0.05, longitudeDelta: 0.05)
        )
        mapPosition = .region(region)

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
        isFollowingUser = false
        locationManager.stopUpdating()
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

        if let json = await BackendReferenceService.shared.fetchTKGMParcel(
            lat: coordinate.latitude,
            lng: coordinate.longitude
        ), let parsed = Self.parseTKGM(from: json) {
            TKGMParcelCache.set(parsed, for: coordinate)
            return parsed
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

    /// Alt yarıdaki detay sheet’e yer açmak için kamerayı hafif güneye kaydırır.
    func focusCoordinateAboveSheet(_ coordinate: CLLocationCoordinate2D) {
        let span = MKCoordinateSpan(latitudeDelta: 0.045, longitudeDelta: 0.045)
        let adjusted = CLLocationCoordinate2D(
            latitude: coordinate.latitude - span.latitudeDelta * 0.22,
            longitude: coordinate.longitude
        )
        region = MKCoordinateRegion(center: adjusted, span: span)
        mapPosition = .region(region)
    }

}
