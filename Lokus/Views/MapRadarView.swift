// MIT License
// Copyright (c) 2025 Sinan Nergiz — Lokus

import MapKit
import SwiftUI

/// Tam ekran harita radarı — konum takibi ve dokunuş/pin desteği.
struct MapRadarView: View {
    @StateObject private var viewModel = MapViewModel()
    @ObservedObject private var router = AppRouter.shared
    @State private var showInfoSheet = false
    @State private var showMarketOverview = false
    @State private var sheetDetent: PresentationDetent = MapInfoSheetDetents.half
    @StateObject private var addressSearch = AddressSearchModel()
    @State private var searchText = ""
    @AppStorage(Constants.hasCompletedDiscoverTourKey) private var hasCompletedDiscoverTour = false

    var body: some View {
        NavigationStack {
            MapReader { proxy in
                mapContent
                    .mapStyle(resolvedMapStyle(for: viewModel.mapBaseStyle))
                    .ignoresSafeArea()
                    .simultaneousGesture(tapSelectGesture(proxy: proxy))
            }
            .overlay(alignment: .top) {
                // Üstte banner, hemen altında logo + piyasa (yan yana değil, alt alta).
                VStack(spacing: 8) {
                    AdBannerStrip(transparentBackground: true)
                    mapTopChrome
                }
                .safeAreaPadding(.top, 4)
            }
            .overlay(alignment: .top) {
                topBadges
                    .safeAreaPadding(.top, 120)
            }
            .overlay(alignment: .bottom) {
                mapControls
                    .padding(.horizontal, 16)
                    .padding(.bottom, peekBarVisible ? 88 : 12)
            }
            .overlay(alignment: .bottom) {
                if !showInfoSheet {
                    addressSearchBar
                        .padding(.horizontal, 16)
                        .padding(.bottom, peekBarVisible ? 88 : 72)
                }
            }
            .safeAreaInset(edge: .bottom, spacing: 0) {
                if peekBarVisible {
                    MapInfoPeekBar(
                        title: viewModel.selectedVillage?.name ?? "Seçili konum",
                        subtitle: peekSubtitle,
                        onOpen: {
                            sheetDetent = MapInfoSheetDetents.half
                            showInfoSheet = true
                        },
                        onDismiss: {
                            viewModel.clearSelection()
                        }
                    )
                    .padding(.bottom, 6)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
                }
            }
            .toolbar(.hidden, for: .navigationBar)
            .sheet(isPresented: $showMarketOverview) {
                NavigationStack {
                    MarketOverviewView { province in
                        showMarketOverview = false
                        openProvinceOnMap(province)
                    } onSelectSample: { coordinate in
                        showMarketOverview = false
                        Task {
                            await viewModel.handlePendingCoordinate(coordinate)
                            presentInfoSheet()
                            hasCompletedDiscoverTour = true
                        }
                    }
                    .toolbar {
                        ToolbarItem(placement: .topBarTrailing) {
                            Button("Kapat") { showMarketOverview = false }
                        }
                    }
                }
            }
            .sheet(isPresented: $showInfoSheet, onDismiss: {
                // Aşağı kaydırınca seçim kalır — peek çubuk görünür.
            }) {
                infoSheetContent
                    .frame(maxWidth: .infinity)
                    .clipped()
                    .mapInfoSheetStyle(detent: $sheetDetent)
            }
            .alert(
                "Hata",
                isPresented: Binding(
                    get: { viewModel.errorMessage != nil },
                    set: { if !$0 { viewModel.errorMessage = nil } }
                )
            ) {
                Button("Tamam", role: .cancel) {}
            } message: {
                Text(viewModel.errorMessage ?? "")
            }
            .task {
                viewModel.refreshGeoLayers()
                viewModel.refreshRentalYieldMarkers()
                if let pending = router.pendingCoordinate {
                    await viewModel.handlePendingCoordinate(pending)
                    router.pendingCoordinate = nil
                    presentInfoSheet()
                }
            }
            .onChange(of: router.pendingCoordinate?.latitude) { _, _ in
                guard let coordinate = router.pendingCoordinate else { return }
                Task {
                    await viewModel.handlePendingCoordinate(coordinate)
                    router.pendingCoordinate = nil
                    presentInfoSheet()
                }
            }
            .onChange(of: viewModel.selectedVillage) { _, newValue in
                if newValue != nil {
                    presentInfoSheet()
                }
            }
            .animation(.spring(response: 0.3, dampingFraction: 0.85), value: peekBarVisible)
        }
    }

    /// Logo + Piyasa — aynı boyutta (~44 pt), banner'ın altında şeffaf.
    private var mapTopChrome: some View {
        let controlSize: CGFloat = 44
        return HStack(alignment: .center, spacing: 12) {
            Image("LokusLogo")
                .resizable()
                .renderingMode(.original)
                .scaledToFit()
                .frame(width: controlSize, height: controlSize)
                .shadow(color: .black.opacity(0.4), radius: 6, y: 2)
                .accessibilityLabel("Lokus")

            Spacer(minLength: 8)

            Button {
                showMarketOverview = true
            } label: {
                Image(systemName: "chart.bar.doc.horizontal")
                    .font(.title3)
                    .foregroundStyle(Color("AccentOrange"))
                    .frame(width: controlSize, height: controlSize)
                    .background(.ultraThinMaterial, in: Circle())
                    .shadow(radius: 2)
            }
            .accessibilityLabel("Piyasa Panorama")
        }
        .padding(.horizontal, 14)
    }

    private var peekBarVisible: Bool {
        viewModel.selectedVillage != nil && !showInfoSheet
    }

    private var peekSubtitle: String? {
        guard let settlement = viewModel.resolvedSettlement else { return nil }
        return "\(settlement.districtName), \(settlement.provinceName)"
    }

    @ViewBuilder
    private var infoSheetContent: some View {
        if viewModel.selectedVillage != nil {
            Group {
                if let geo = viewModel.locationAnalysisResult {
                    LocationAnalysisSheet(
                        data: geo,
                        settlement: viewModel.resolvedSettlement,
                        coordinate: viewModel.lastTappedCoordinate,
                        environmentProfile: viewModel.environmentProfile,
                        village: viewModel.selectedVillage,
                        nearestFault: viewModel.nearestFault,
                        faultAnalysis: viewModel.faultAnalysis,
                        tkgmLookup: viewModel.tkgmParcelLookup,
                        onDismiss: dismissInfoSheetAndClear,
                        onRefresh: { await refreshMapSelection() },
                        showCachedBanner: viewModel.showingCachedGeoData
                    )
                } else if let village = viewModel.selectedVillage {
                    BottomSheetView(
                        village: village,
                        coordinate: viewModel.lastTappedCoordinate,
                        settlement: viewModel.resolvedSettlement,
                        priceEstimate: viewModel.priceEstimate,
                        lokusScore: viewModel.lokusScore,
                        nearestFault: viewModel.nearestFault,
                        faultAnalysis: viewModel.faultAnalysis,
                        environmentProfile: viewModel.environmentProfile,
                        tkgmLookup: viewModel.tkgmParcelLookup,
                        onDismiss: dismissInfoSheetAndClear,
                        onZoningUpdated: {
                            Task {
                                await viewModel.resolveVillage(
                                    for: viewModel.lastTappedCoordinate,
                                    addPin: !viewModel.pins.isEmpty,
                                    updateSelection: true
                                )
                            }
                        },
                        onRefresh: { await refreshMapSelection() }
                    )
                }
            }
        }
    }

    private func presentInfoSheet() {
        sheetDetent = MapInfoSheetDetents.half
        showInfoSheet = true
        viewModel.focusCoordinateAboveSheet(viewModel.lastTappedCoordinate)
    }

    private func openProvinceOnMap(_ province: ProvinceIndex) {
        guard let coordinate = ProvinceMapFocus.defaultCoordinate(for: province) else { return }
        Task {
            await viewModel.handlePendingCoordinate(coordinate)
            presentInfoSheet()
            hasCompletedDiscoverTour = true
        }
    }

    private func dismissInfoSheetAndClear() {
        showInfoSheet = false
        viewModel.clearSelection()
    }

    private func refreshMapSelection() async {
        _ = await RemoteDataSyncService.shared.sync(force: true)
        await viewModel.resolveVillage(
            for: viewModel.lastTappedCoordinate,
            addPin: !viewModel.pins.isEmpty,
            updateSelection: true
        )
    }

    private var mapContent: some View {
        Map(position: $viewModel.mapPosition, interactionModes: .all) {
            UserAnnotation()
            selectionMarker
            geoLayerOverlays
            rentalYieldAnnotations
            faultOverlays
            highVoltageOverlays
            pinAnnotations
        }
        .onMapCameraChange(frequency: .onEnd) { context in
            viewModel.updateVisibleRegion(context.region)
        }
    }

    @MapContentBuilder
    private var selectionMarker: some MapContent {
        if viewModel.selectedVillage != nil, viewModel.pins.isEmpty {
            Annotation("Seçili", coordinate: viewModel.lastTappedCoordinate, anchor: .bottom) {
                Image(systemName: "mappin.circle.fill")
                    .font(.title2)
                    .foregroundStyle(Color("AccentOrange"))
                    .shadow(radius: 2)
            }
        }
    }

    @MapContentBuilder
    private var rentalYieldAnnotations: some MapContent {
        if viewModel.activeOverlays.contains(.rentalYield) {
            ForEach(viewModel.rentalYieldMarkers) { marker in
                Annotation(marker.districtName, coordinate: marker.coordinate) {
                    VStack(spacing: 2) {
                        Text(String(format: "%.1f%%", marker.yieldPercent))
                            .font(.caption2.bold())
                            .padding(.horizontal, 6)
                            .padding(.vertical, 3)
                            .background(yieldBandColor(marker.yieldPercent).opacity(0.85), in: Capsule())
                            .foregroundStyle(.white)
                        Text(marker.districtName)
                            .font(.system(size: 9, weight: .semibold))
                            .padding(.horizontal, 4)
                            .padding(.vertical, 2)
                            .background(.ultraThinMaterial, in: Capsule())
                    }
                }
            }
        }
    }

    @MapContentBuilder
    private var geoLayerOverlays: some MapContent {
        ForEach(viewModel.geoLayerFeatures.filter { viewModel.activeOverlays.contains($0.layer) }) { feature in
            switch feature.geometry {
            case .polygon(let coords):
                MapPolygon(coordinates: coords)
                    .foregroundStyle(feature.fillColor)
                    .stroke(feature.strokeColor, lineWidth: feature.lineWidth)
            case .polyline(let coords):
                MapPolyline(coordinates: coords)
                    .stroke(feature.strokeColor, lineWidth: feature.lineWidth)
            }
        }
    }

    @MapContentBuilder
    private var faultOverlays: some MapContent {
        if viewModel.activeOverlays.contains(.faultLines) {
            ForEach(viewModel.faultLines.filter(\.isActiveFault)) { fault in
                MapPolyline(coordinates: [fault.startCoordinate, fault.endCoordinate])
                    .stroke(Color("DangerRed").opacity(0.85), lineWidth: 3)
            }
        }
    }

    @MapContentBuilder
    private var highVoltageOverlays: some MapContent {
        if viewModel.activeOverlays.contains(.highVoltageLines) {
            ForEach(viewModel.highVoltageLines) { line in
                MapPolyline(coordinates: [line.startCoordinate, line.endCoordinate])
                    .stroke(Color.yellow.opacity(0.9), lineWidth: 2.5)
            }
            ForEach(viewModel.highVoltageCrossings) { crossing in
                Annotation(crossing.name, coordinate: crossing.coordinate) {
                    Image(systemName: "bolt.horizontal.circle.fill")
                        .font(.caption)
                        .foregroundStyle(.yellow)
                        .padding(4)
                        .background(.ultraThinMaterial, in: Circle())
                }
            }
        }
    }

    @MapContentBuilder
    private var pinAnnotations: some MapContent {
        ForEach(viewModel.pins) { pin in
            Annotation(pin.title, coordinate: pin.coordinate, anchor: .bottom) {
                PinView(pin: pin)
                    .onTapGesture {
                        viewModel.selectPin(pin)
                        presentInfoSheet()
                    }
            }
        }
    }

    private func tapSelectGesture(proxy: MapProxy) -> some Gesture {
        SpatialTapGesture()
            .onEnded { value in
                AdMobService.shared.recordUserInteraction()
                guard let coordinate = proxy.convert(value.location, from: .local) else { return }
                viewModel.addPin(at: coordinate)
                presentInfoSheet()
            }
    }

    @ViewBuilder
    private var topBadges: some View {
        if let selected = viewModel.selectedVillage, showInfoSheet {
            SelectedLocationBadge(village: selected, isPinned: !viewModel.pins.isEmpty)
        } else if let nearest = viewModel.nearestVillage, viewModel.selectedVillage == nil {
            NearestLocationBadge(village: nearest)
        }

        if viewModel.isLoading {
            ProgressView("Konum analiz ediliyor…")
                .padding(10)
                .background(.ultraThinMaterial, in: Capsule())
        }
    }

    private var mapControls: some View {
        HStack {
            MapLayerToolbar(
                activeOverlays: $viewModel.activeOverlays,
                mapBaseStyle: $viewModel.mapBaseStyle
            )
            Spacer()
            Button {
                Task { await viewModel.recenterToUser() }
            } label: {
                Image(systemName: viewModel.isFollowingUser ? "location.fill" : "location")
                    .font(.title3)
                    .foregroundStyle(Color("AccentOrange"))
                    .padding(12)
                    .background(.ultraThinMaterial, in: Circle())
                    .shadow(radius: 2)
            }
            .accessibilityLabel("Konumuma dön")
        }
    }

    private func yieldBandColor(_ yieldPercent: Double) -> Color {
        Color(RentalYieldAnalyzer.colorBand(for: yieldPercent))
    }

    @ViewBuilder
    private var addressSearchBar: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 8) {
                Image(systemName: "magnifyingglass")
                    .foregroundStyle(.secondary)
                TextField("Adres / mahalle ara", text: $searchText)
                    .textInputAutocapitalization(.words)
                    .disableAutocorrection(true)
                    .onChange(of: searchText) { _, newValue in
                        addressSearch.update(query: newValue)
                    }
                    .onSubmit {
                        Task { await searchAndOpenFirstMatch() }
                    }
                if !searchText.isEmpty {
                    Button {
                        searchText = ""
                        addressSearch.clear()
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                            .foregroundStyle(.secondary)
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(12)
            .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 12))

            if !addressSearch.completions.isEmpty {
                VStack(spacing: 0) {
                    ForEach(addressSearch.completions.prefix(6), id: \.self) { completion in
                        Button {
                            Task { await openCompletion(completion) }
                        } label: {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(completion.title)
                                    .font(.caption.bold())
                                    .foregroundStyle(.primary)
                                    .frame(maxWidth: .infinity, alignment: .leading)
                                if !completion.subtitle.isEmpty {
                                    Text(completion.subtitle)
                                        .font(.caption2)
                                        .foregroundStyle(.secondary)
                                        .frame(maxWidth: .infinity, alignment: .leading)
                                }
                            }
                            .padding(.horizontal, 12)
                            .padding(.vertical, 8)
                        }
                        .buttonStyle(.plain)
                    }
                }
                .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 12))
            }
        }
    }

    private func openCompletion(_ completion: MKLocalSearchCompletion) async {
        let request = MKLocalSearch.Request(completion: completion)
        do {
            let response = try await MKLocalSearch(request: request).start()
            if let coordinate = response.mapItems.first?.placemark.coordinate {
                searchText = completion.title
                addressSearch.clear()
                await viewModel.handlePendingCoordinate(coordinate)
                presentInfoSheet()
            }
        } catch {
            viewModel.errorMessage = "Adres aranamadı."
        }
    }

    private func searchAndOpenFirstMatch() async {
        let query = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !query.isEmpty else { return }
        let request = MKLocalSearch.Request()
        request.naturalLanguageQuery = query
        request.resultTypes = .address
        do {
            let response = try await MKLocalSearch(request: request).start()
            if let coordinate = response.mapItems.first?.placemark.coordinate {
                addressSearch.clear()
                await viewModel.handlePendingCoordinate(coordinate)
                presentInfoSheet()
            }
        } catch {
            viewModel.errorMessage = "Adres aranamadı."
        }
    }
}

@MainActor
private final class AddressSearchModel: NSObject, ObservableObject, MKLocalSearchCompleterDelegate {
    @Published var completions: [MKLocalSearchCompletion] = []

    private let completer = MKLocalSearchCompleter()

    override init() {
        super.init()
        completer.delegate = self
        completer.resultTypes = .address
    }

    func update(query: String) {
        let text = query.trimmingCharacters(in: .whitespacesAndNewlines)
        if text.count < 2 {
            completions = []
            return
        }
        completer.queryFragment = text
    }

    func clear() {
        completions = []
    }

    func completerDidUpdateResults(_ completer: MKLocalSearchCompleter) {
        completions = completer.results
    }

    func completer(_ completer: MKLocalSearchCompleter, didFailWithError error: Error) {
        completions = []
    }
}

private func resolvedMapStyle(for base: MapBaseStyle) -> MapStyle {
    switch base {
    case .standard:
        .standard(elevation: .realistic)
    case .satellite:
        .imagery(elevation: .realistic)
    case .hybrid:
        .hybrid(elevation: .realistic)
    }
}

/// Harita pin görünümü.
struct PinView: View {
    let pin: MapPin

    var body: some View {
        VStack(spacing: 2) {
            Image(systemName: "mappin.circle.fill")
                .font(.title)
                .foregroundStyle(Color("AccentOrange"))
                .shadow(radius: 2)
            Text(pin.title)
                .font(.caption2.bold())
                .padding(.horizontal, 6)
                .padding(.vertical, 2)
                .background(.ultraThinMaterial, in: Capsule())
        }
    }
}

/// Seçili bölge rozeti.
struct SelectedLocationBadge: View {
    let village: Village
    let isPinned: Bool

    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: isPinned ? "mappin.and.ellipse" : "scope")
                .foregroundStyle(Color("AccentOrange"))
            Text(isPinned ? "Seçili: \(village.name)" : "Bölge: \(village.name)")
                .font(.subheadline.bold())
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 8)
        .background(.ultraThinMaterial, in: Capsule())
        .padding(.horizontal)
    }
}

/// En yakın yerleşim rozeti.
struct NearestLocationBadge: View {
    let village: Village

    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: "location.fill")
                .foregroundStyle(Color("AccentOrange"))
            Text("En yakın: \(village.name)")
                .font(.subheadline.bold())
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 8)
        .background(.ultraThinMaterial, in: Capsule())
        .padding(.horizontal)
    }
}

#Preview {
    MapRadarView()
}
