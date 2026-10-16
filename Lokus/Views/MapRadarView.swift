// MIT License
// Copyright (c) 2025 Sinan Nergiz — Lokus

import MapKit
import SwiftUI
import UIKit

/// Tam ekran harita radarı — konum takibi ve dokunuş/pin desteği.
struct MapRadarView: View {
    @StateObject private var viewModel = MapViewModel()
    @ObservedObject private var router = AppRouter.shared
    @ObservedObject private var recentLocations = RecentLocationsStore.shared
    @State private var showInfoSheet = false
    @State private var showMarketOverview = false
    @State private var sheetDetent: PresentationDetent = MapInfoSheetDetents.half
    @StateObject private var addressSearch = AddressSearchModel()
    @State private var searchText = ""
    @FocusState private var isSearchFocused: Bool
    @AppStorage(Constants.hasCompletedDiscoverTourKey) private var hasCompletedDiscoverTour = false
    @State private var showLocationTourPrompt = false
    @State private var isShadowPanelExpanded = false
    @State private var showSolarPaywall = false
    @ObservedObject private var solarLimits = SolarLimitManager.shared
    @AppStorage("lokus_minimal_mode") private var isMinimalMode = false

    var body: some View {
        NavigationStack {
            MapReader { proxy in
                mapContent
                    .mapStyle(resolvedMapStyle(for: viewModel.mapBaseStyle))
                    .onTapGesture { screenPoint in
                        AdMobService.shared.recordUserInteraction()
                        dismissAddressSearch()
                        guard let coordinate = proxy.convert(screenPoint, from: .local) else { return }
                        
                        // Apple Maps / Google Maps standardında dokunsal geri bildirim (Haptic)
                        let generator = UIImpactFeedbackGenerator(style: .medium)
                        generator.prepare()
                        generator.impactOccurred()
                        
                        viewModel.addPin(at: coordinate)
                        isShadowPanelExpanded = true
                        presentInfoSheet()
                    }
            }
            .ignoresSafeArea()
            .overlay(alignment: .top) {
                // Üstte banner, hemen altında logo + [Arsa/Konut] Seçici + piyasa + sadeleştirme butonu
                VStack(spacing: 8) {
                    AdBannerStrip(transparentBackground: true)
                    mapTopChrome
                    if !isMinimalMode && !recentLocations.locations.isEmpty && !showInfoSheet {
                        recentLocationsRow
                            .transition(.move(edge: .top).combined(with: .opacity))
                    }
                }
                .safeAreaPadding(.top, 4)
                .animation(.spring(response: 0.38, dampingFraction: 0.8), value: isMinimalMode)
            }
            .overlay(alignment: .top) {
                if !isMinimalMode {
                    topBadges
                        .safeAreaPadding(.top, recentLocations.locations.isEmpty ? 120 : 168)
                        .transition(.opacity)
                }
            }
            .overlay(alignment: .bottom) {
                mapControls
                    .padding(.horizontal, 16)
                    // Arama çubuğunun ve özet peek bar'ının üstünde kalır; özet açıldığında yukarı kayar.
                    .padding(.bottom, peekBarVisible ? 148 : 80)
                    .animation(.spring(response: 0.35, dampingFraction: 0.8), value: peekBarVisible)
                    .opacity(isSearchFocused || addressSearch.isActive ? 0.35 : 1)
                    .allowsHitTesting(!(isSearchFocused || addressSearch.isActive))
                    .zIndex(1)
            }
            .overlay(alignment: .bottom) {
                VStack(spacing: 8) {
                    // Detay kartı aşağı alındığında veya Güneş butonuna basıldığında açılan tam enine Güneş & Gölge Çubuğu
                    if !showInfoSheet && isShadowPanelExpanded {
                        SolarShadowHorizontalBar(viewModel: viewModel, isVisible: $isShadowPanelExpanded)
                            .transition(.move(edge: .bottom).combined(with: .opacity))
                    }

                    if !showInfoSheet {
                        addressSearchBar
                    }
                }
                .padding(.horizontal, 16)
                .padding(.bottom, peekBarVisible ? 82 : 18)
                .animation(.spring(response: 0.35, dampingFraction: 0.8), value: peekBarVisible)
                .animation(.spring(response: 0.35, dampingFraction: 0.8), value: isShadowPanelExpanded)
                .zIndex(2)
            }
            .overlay(alignment: .topTrailing) {
                if viewModel.isLoadingParcelBoundary {
                    HStack(spacing: 6) {
                        ProgressView()
                            .controlSize(.small)
                            .tint(Color("AccentOrange"))
                        Text("Parsel yükleniyor…")
                            .font(.caption2.weight(.medium))
                            .foregroundStyle(.secondary)
                    }
                    .padding(.horizontal, 10)
                    .padding(.vertical, 6)
                    .background(.ultraThinMaterial, in: Capsule())
                    .padding(.trailing, 16)
                    .safeAreaPadding(.top, 8)
                    .transition(.opacity.combined(with: .scale(scale: 0.9)))
                    .animation(.easeInOut(duration: 0.25), value: viewModel.isLoadingParcelBoundary)
                }
            }

            .overlay {
                if !hasCompletedDiscoverTour {
                    InteractiveCoachTourOverlay(isPresented: Binding(
                        get: { !hasCompletedDiscoverTour },
                        set: { if !$0 { hasCompletedDiscoverTour = true } }
                    ))
                    .zIndex(10)
                }
            }
            .onAppear {
                SettlementReferenceStore.preloadSearchIndex()
            }
            .safeAreaInset(edge: .bottom, spacing: 0) {
                if peekBarVisible {
                    MapInfoPeekBar(
                        title: viewModel.selectedVillage?.name ?? "Seçili konum",
                        subtitle: peekSubtitle,
                        onOpen: {
                            dismissAddressSearch()
                            sheetDetent = MapInfoSheetDetents.half
                            showInfoSheet = true
                        },
                        onDismiss: {
                            dismissAddressSearch()
                            viewModel.clearSelection()
                        }
                    )
                    .padding(.bottom, 6)
                    .zIndex(3)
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
            .sheet(isPresented: $showSolarPaywall) {
                SolarLimitPaywallSheet()
                    .presentationDetents([.medium, .large])
                    .presentationDragIndicator(.visible)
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
                    hasCompletedDiscoverTour = true
                } else if !hasCompletedDiscoverTour {
                    await runFirstDiscoverTour()
                }
            }
            .alert("Konumunuzla başlayın", isPresented: $showLocationTourPrompt) {
                Button("Konumu Aç") {
                    Task {
                        await viewModel.startLocationTracking()
                        try? await Task.sleep(nanoseconds: 1_200_000_000)
                        if await viewModel.recenterToUserIfAvailable() {
                            presentInfoSheet()
                            hasCompletedDiscoverTour = true
                        }
                    }
                }
                Button("Haritada seç / ara", role: .cancel) {
                    hasCompletedDiscoverTour = true
                }
            } message: {
                Text("İlk analiz için cihaz konumunu kullanırız. İzin yoksa haritaya dokunun veya adres arayın — sabit bir örnek şehir yüklenmez.")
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
                // Yalnızca yeni geçerli sonuç geldiğinde sheet aç — yükleme temizliği flicker yapmasın.
                if newValue != nil {
                    presentInfoSheet()
                }
            }
            .onChange(of: viewModel.userOverrideActive) { _, overridden in
                if overridden {
                    showLocationTourPrompt = false
                }
            }
            .onChange(of: showInfoSheet) { _, open in
                if open { dismissAddressSearch() }
            }
        }
    }

    /// Logo + [Arsa / Konut] Seçici + Piyasa Butonu
    private var mapTopChrome: some View {
        let controlSize: CGFloat = 42
        return HStack(alignment: .center, spacing: 10) {
            Image("LokusLogo")
                .resizable()
                .renderingMode(.original)
                .scaledToFit()
                .frame(width: controlSize, height: controlSize)
                .shadow(color: .black.opacity(0.4), radius: 6, y: 2)
                .accessibilityLabel("Lokus")

            Spacer(minLength: 4)

            // Belirgin ve modern [Arsa/Tarla] - [Konut] Kategori Seçici
            CategorySegmentedPicker(selectedCategory: $viewModel.selectedCategory)

            Spacer(minLength: 4)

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

            // Ekranı sadeleştir / Odak Modu butonu
            Button {
                withAnimation(.spring(response: 0.36, dampingFraction: 0.78)) {
                    isMinimalMode.toggle()
                    let haptic = UIImpactFeedbackGenerator(style: .medium)
                    haptic.prepare()
                    haptic.impactOccurred()
                }
            } label: {
                Image(systemName: isMinimalMode ? "arrow.up.left.and.arrow.down.right" : "eye.slash")
                    .font(.system(size: 15, weight: .bold))
                    .foregroundStyle(isMinimalMode ? Color("AccentOrange") : .secondary)
                    .frame(width: controlSize, height: controlSize)
                    .background(.ultraThinMaterial, in: Circle())
                    .shadow(radius: 2)
            }
            .accessibilityLabel(isMinimalMode ? "Panelleri Göster" : "Sade Harita Modu")
        }
        .padding(.horizontal, 14)
    }

    private var recentLocationsRow: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(recentLocations.locations) { item in
                    Button {
                        Task {
                            await viewModel.handlePendingCoordinate(item.coordinate)
                            presentInfoSheet()
                            hasCompletedDiscoverTour = true
                        }
                    } label: {
                        HStack(spacing: 4) {
                            Image(systemName: "clock.arrow.circlepath")
                                .font(.caption2)
                            Text(item.chipTitle)
                                .font(.caption.weight(.semibold))
                                .lineLimit(1)
                        }
                        .padding(.horizontal, 10)
                        .padding(.vertical, 7)
                        .background(.ultraThinMaterial, in: Capsule())
                        .overlay(
                            Capsule().stroke(Color("AccentOrange").opacity(0.35), lineWidth: 1)
                        )
                        .foregroundStyle(Color("AccentOrange"))
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("explore.recent.\(item.id.uuidString)")
                    .accessibilityLabel("Son konum \(item.chipTitle)")
                }

                Button {
                    withAnimation(.spring(response: 0.35, dampingFraction: 0.8)) {
                        recentLocations.clearAll()
                        let haptic = UIImpactFeedbackGenerator(style: .light)
                        haptic.prepare()
                        haptic.impactOccurred()
                    }
                } label: {
                    Image(systemName: "xmark")
                        .font(.system(size: 10, weight: .bold))
                        .foregroundStyle(.secondary)
                        .padding(8)
                        .background(.ultraThinMaterial, in: Circle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Son konumları kapat")
            }
            .padding(.horizontal, 14)
        }
        .accessibilityIdentifier("explore.recentLocations")
    }

    private var peekBarVisible: Bool {
        viewModel.selectedVillage != nil && !showInfoSheet
    }

    private var peekSubtitle: String? {
        guard let settlement = viewModel.resolvedSettlement else { return nil }
        return "\(settlement.districtName) / \(settlement.provinceName)"
    }

    @ViewBuilder
    private var infoSheetContent: some View {
        if let geo = viewModel.locationAnalysisResult, viewModel.selectedVillage != nil {
            LocationAnalysisSheet(
                data: geo,
                category: viewModel.selectedCategory,
                settlement: viewModel.resolvedSettlement,
                coordinate: viewModel.lastTappedCoordinate,
                environmentProfile: viewModel.environmentProfile,
                village: viewModel.selectedVillage,
                priceEstimate: viewModel.priceEstimate,
                nearestFault: viewModel.nearestFault,
                faultAnalysis: viewModel.faultAnalysis,
                tkgmLookup: viewModel.tkgmParcelLookup,
                dsiWaterReport: viewModel.dsiWaterReport,
                highVoltageProximity: viewModel.highVoltageProximity,
                housingFactorsReport: viewModel.housingFactorsReport,
                onDismiss: dismissInfoSheet,
                onRefresh: { await refreshMapSelection() },
                showCachedBanner: viewModel.showingCachedGeoData || viewModel.showingOfflineAnalysisCache
            )
        } else if let village = viewModel.selectedVillage {
            BottomSheetView(
                village: village,
                coordinate: viewModel.lastTappedCoordinate,
                category: viewModel.selectedCategory,
                settlement: viewModel.resolvedSettlement,
                priceEstimate: viewModel.priceEstimate,
                lokusScore: viewModel.lokusScore,
                nearestFault: viewModel.nearestFault,
                faultAnalysis: viewModel.faultAnalysis,
                environmentProfile: viewModel.environmentProfile,
                tkgmLookup: viewModel.tkgmParcelLookup,
                dsiWaterReport: viewModel.dsiWaterReport,
                highVoltageProximity: viewModel.highVoltageProximity,
                housingFactorsReport: viewModel.housingFactorsReport,
                onDismiss: dismissInfoSheet,
                onZoningUpdated: {
                    Task {
                        await viewModel.resolveVillage(
                            for: viewModel.lastTappedCoordinate,
                            addPin: !viewModel.pins.isEmpty,
                            updateSelection: true
                        )
                    }
                },
                onRefresh: { await refreshMapSelection() },
                showCachedBanner: viewModel.showingCachedGeoData || viewModel.showingOfflineAnalysisCache
            )
        } else {
            VStack(spacing: 16) {
                ProgressView("Konum analiz ediliyor…")
                    .tint(Color("AccentOrange"))
                Text(viewModel.selectionParcelOrTitle ?? "Seçilen nokta çözümleniyor…")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
            .padding(32)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .accessibilityIdentifier("explore.analyzing")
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

    /// Detay kartını aşağı indirdiğinde seçimi SİLMEZ; haritada ve peek bar'da tutar.
    private func dismissInfoSheet() {
        showInfoSheet = false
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
            budgetFilterAnnotations
            faultOverlays
            highVoltageOverlays
            waterBasinOverlays
            pinAnnotations
            selectedPointWaterFeatureOverlay
            illuminationConeOverlay
            softPenumbraOverlay
            shadowConeOverlay
            buildingFootprintOverlay
            sunRayOverlay
            sunAnnotation
            parcelBoundaryOverlay
        }
        .onMapCameraChange(frequency: .onEnd) { context in
            viewModel.updateVisibleRegion(context.region)
        }
    }

    /// Güneşten parsele doğru açılan doğal difüz aydınlatma konisi (sıfır çizgi, yumuşak ışık yıkaması).
    @MapContentBuilder
    private var illuminationConeOverlay: some MapContent {
        if let cone = viewModel.illuminationPolygon, cone.count >= 3 {
            MapPolygon(coordinates: cone)
                .foregroundStyle(
                    LinearGradient(
                        colors: [
                            Color.yellow.opacity(0.25),
                            Color.orange.opacity(0.10),
                            Color.yellow.opacity(0.02)
                        ],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                )
        }
    }

    /// Yumuşak dış yarıgölge (Penumbra) difüzyon katmanı — sıfır çizgi, zemine doğal geçiş.
    @MapContentBuilder
    private var softPenumbraOverlay: some MapContent {
        if let cone = viewModel.softPenumbraPolygon, cone.count >= 3 {
            MapPolygon(coordinates: cone)
                .foregroundStyle(Color.black.opacity(0.12))
        }
    }

    /// Parselden geriye doğru yayılan ana zemin gölgesi (Umbra — sıfır çizgi, yumuşak degrade).
    @MapContentBuilder
    private var shadowConeOverlay: some MapContent {
        if let cone = viewModel.shadowPolygon, cone.count >= 3 {
            MapPolygon(coordinates: cone)
                .foregroundStyle(
                    LinearGradient(
                        colors: [
                            Color.black.opacity(0.55),
                            Color.black.opacity(0.30),
                            Color.black.opacity(0.08)
                        ],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                )
        }
    }

    /// 3D Bina kütlesi mimari taban izdüşümü (ayak izi ve derinlik konturu).
    @MapContentBuilder
    private var buildingFootprintOverlay: some MapContent {
        if let footprint = viewModel.buildingFootprintPolygon, footprint.count >= 3 {
            MapPolygon(coordinates: footprint)
                .foregroundStyle(Color.cyan.opacity(0.18))
            MapPolyline(coordinates: footprint + [footprint[0]])
                .stroke(Color.cyan.opacity(0.75), lineWidth: 1.5)
        }
    }

    /// Güneşten yapıya uzanan altın sarısı rehber ışık demeti.
    @MapContentBuilder
    private var sunRayOverlay: some MapContent {
        if let ray = viewModel.sunRayPolyline, ray.count >= 2 {
            MapPolyline(coordinates: ray)
                .stroke(
                    LinearGradient(
                        colors: [Color.yellow.opacity(0.85), Color.orange.opacity(0.25)],
                        startPoint: .top,
                        endPoint: .bottom
                    ),
                    style: StrokeStyle(lineWidth: 1.5, dash: [5, 4])
                )
        }
    }

    /// Güneş konumu anotasyonu — gölgenin tam tersi yönde, yüksek kontrastlı ve 3D ışık huzmeli tasarım.
    @MapContentBuilder
    private var sunAnnotation: some MapContent {
        if let sunPos = viewModel.sunPosition {
            Annotation("Güneş", coordinate: sunPos, anchor: .center) {
                ZStack {
                    // Dış ışık halesi (Geniş parlama / Sunburst aura)
                    Circle()
                        .fill(
                            RadialGradient(
                                colors: [
                                    Color.yellow.opacity(0.45),
                                    Color.orange.opacity(0.20),
                                    Color.clear
                                ],
                                center: .center,
                                startRadius: 8,
                                endRadius: 28
                            )
                        )
                        .frame(width: 56, height: 56)

                    // Orta parlama çemberi
                    Circle()
                        .stroke(Color.yellow.opacity(0.65), lineWidth: 1.5)
                        .frame(width: 36, height: 36)

                    // Güneş ikonu ve arka plan kontrast diski
                    Circle()
                        .fill(
                            LinearGradient(
                                colors: [Color.yellow, Color.orange, Color.red.opacity(0.85)],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                        )
                        .frame(width: 26, height: 26)
                        .shadow(color: .black.opacity(0.4), radius: 4, y: 1.5)

                    Image(systemName: "sun.max.fill")
                        .font(.system(size: 16, weight: .black))
                        .foregroundStyle(.white)
                        .shadow(color: .yellow, radius: 4)
                }
            }
        }
    }

    /// TKGM parsel sınır poligonu — içi hafif kırmızı şeffaf, kenarı kalın kırmızı.
    @MapContentBuilder
    private var parcelBoundaryOverlay: some MapContent {
        if let boundary = viewModel.parcelBoundary, boundary.count >= 3 {
            MapPolygon(coordinates: boundary)
                .foregroundStyle(Color.red.opacity(0.12))
                .stroke(Color.red, lineWidth: 4.0)
        }
    }

    @MapContentBuilder
    private var budgetFilterAnnotations: some MapContent {
        if viewModel.budgetFilterEnabled {
            ForEach(viewModel.budgetMarkers) { marker in
                Annotation(marker.districtName, coordinate: marker.coordinate) {
                    VStack(spacing: 2) {
                        Text("\(Int(marker.housePricePerM2 / 1000))B ₺")
                            .font(.caption2.bold())
                            .padding(.horizontal, 6)
                            .padding(.vertical, 3)
                            .background(Color("SuccessGreen").opacity(0.9), in: Capsule())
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
    private var selectionMarker: some MapContent {
        if (viewModel.hasActiveSelection || viewModel.selectedVillage != nil), viewModel.pins.isEmpty {
            Annotation("Seçili", coordinate: viewModel.lastTappedCoordinate, anchor: .bottom) {
                Target3DSelectorView(
                    title: viewModel.selectionParcelOrTitle,
                    isSelected: true,
                    category: viewModel.selectedCategory
                )
                .onTapGesture {
                    presentInfoSheet()
                }
            }
        }
    }

    @MapContentBuilder
    private var pinAnnotations: some MapContent {
        ForEach(viewModel.pins) { pin in
            Annotation(pin.title, coordinate: pin.coordinate, anchor: .bottom) {
                Target3DSelectorView(
                    title: pin.title,
                    isSelected: true,
                    category: viewModel.selectedCategory
                )
                .onTapGesture {
                    viewModel.selectPin(pin)
                    presentInfoSheet()
                }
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
                // 1. Deprem Tehlike Koridoru (Yarı Saydam Kırmızı Parlama)
                MapPolyline(coordinates: [fault.startCoordinate, fault.endCoordinate])
                    .stroke(Color.red.opacity(0.22), lineWidth: 10)

                // 2. Ana Diri Fay Kırık Çizgisi
                MapPolyline(coordinates: [fault.startCoordinate, fault.endCoordinate])
                    .stroke(Color("DangerRed"), lineWidth: 3.5)

                // 3. MTA Diri Fay Rozeti (Orta Noktada)
                Annotation(fault.name, coordinate: fault.midCoordinate) {
                    HStack(spacing: 3) {
                        Image(systemName: "waveform.path.ecg")
                            .font(.system(size: 9, weight: .bold))
                            .foregroundStyle(.white)
                        Text(fault.name)
                            .font(.system(size: 8, weight: .bold))
                            .foregroundStyle(.white)
                        Text("(M\(fault.magnitude))")
                            .font(.system(size: 7, weight: .heavy))
                            .foregroundStyle(.yellow)
                    }
                    .padding(.horizontal, 5)
                    .padding(.vertical, 2.5)
                    .background(Color.red.opacity(0.85), in: Capsule())
                    .shadow(color: .black.opacity(0.4), radius: 3)
                }
            }
        }
    }

    @MapContentBuilder
    private var highVoltageOverlays: some MapContent {
        if viewModel.activeOverlays.contains(.highVoltageLines) {
            // 1. İletim Emniyet Koridoru (Geniş Parlama Bandı)
            ForEach(viewModel.highVoltageLines) { line in
                MapPolyline(coordinates: [line.startCoordinate, line.endCoordinate])
                    .stroke(Color.orange.opacity(0.18), lineWidth: 14)
                MapPolyline(coordinates: [line.startCoordinate, line.endCoordinate])
                    .stroke(Color.yellow.opacity(0.95), lineWidth: 3.5)
            }
            // 2. İletim Direkleri ve Trafo Geçişleri (Detaylı kV Rozetleri)
            ForEach(viewModel.highVoltageCrossings) { crossing in
                Annotation(crossing.name, coordinate: crossing.coordinate) {
                    HStack(spacing: 3) {
                        Image(systemName: "bolt.fill")
                            .font(.system(size: 9, weight: .bold))
                            .foregroundStyle(.yellow)
                        Text(crossing.name.contains("380") ? "380 kV" : "154 kV")
                            .font(.system(size: 8, weight: .heavy))
                            .foregroundStyle(.white)
                    }
                    .padding(.horizontal, 5)
                    .padding(.vertical, 2.5)
                    .background(Color.black.opacity(0.75), in: Capsule())
                    .overlay(Capsule().stroke(Color.yellow, lineWidth: 1))
                    .shadow(color: .yellow.opacity(0.5), radius: 3)
                }
            }
        }
    }

    @MapContentBuilder
    private var waterBasinOverlays: some MapContent {
        if viewModel.activeOverlays.contains(.waterBasins) {
            // 1. Dere Yatakları ve Taşkın Hatları (Tüm Koordinat Vektörleri)
            ForEach(DSIWaterBasinService.streamBeds) { stream in
                MapPolyline(coordinates: stream.coordinates)
                    .stroke(Color.cyan.opacity(0.85), lineWidth: 4)
                if let first = stream.coordinates.first {
                    Annotation(stream.name, coordinate: first) {
                        HStack(spacing: 2) {
                            Image(systemName: "water.waves")
                                .font(.system(size: 9))
                                .foregroundStyle(.white)
                            Text(stream.name)
                                .font(.system(size: 8, weight: .bold))
                                .foregroundStyle(.white)
                        }
                        .padding(.horizontal, 4)
                        .padding(.vertical, 2)
                        .background(Color.cyan.opacity(0.8), in: Capsule())
                    }
                }
            }

            // 2. Baraj ve İçme Suyu Havzaları
            ForEach(DSIWaterBasinService.basins) { basin in
                Annotation(basin.name, coordinate: basin.center) {
                    HStack(spacing: 3) {
                        Image(systemName: "drop.fill")
                            .font(.system(size: 9))
                            .foregroundStyle(.cyan)
                        Text(basin.name)
                            .font(.system(size: 8, weight: .bold))
                            .foregroundStyle(.white)
                    }
                    .padding(.horizontal, 5)
                    .padding(.vertical, 2.5)
                    .background(Color.blue.opacity(0.85), in: Capsule())
                }
            }
        }
    }

    /// Haritada bir nokta seçildiğinde o alandaki su havzası, dere yatağı ve taşkın koridorlarını görsel olarak gösterir.
    @MapContentBuilder
    private var selectedPointWaterFeatureOverlay: some MapContent {
        if let dsi = viewModel.dsiWaterReport, (viewModel.hasActiveSelection || viewModel.selectedVillage != nil) {
            // 1. Yakındaki Dere Yatağı ve 50m Taşkın Emniyet Koridoru (4 km içindeyse)
            if let streamCoords = dsi.streamBedCoordinates, let distM = dsi.distanceToStreamM, distM <= 4000.0 {
                // 50m Taşkın emniyet koridoru bandı (şeffaf camgöbeği geniş koridor)
                MapPolyline(coordinates: streamCoords)
                    .stroke(Color.cyan.opacity(0.28), lineWidth: 18)

                // Dere akış omurgası
                MapPolyline(coordinates: streamCoords)
                    .stroke(
                        LinearGradient(
                            colors: [Color.blue, Color.cyan, Color.blue],
                            startPoint: .leading,
                            endPoint: .trailing
                        ),
                        lineWidth: 3.8
                    )

                // Parselden dere yatağına dik mesafe rehber kılavuz çizgisi
                if let closest = dsi.closestStreamCoordinate {
                    MapPolyline(coordinates: [viewModel.lastTappedCoordinate, closest])
                        .stroke(
                            dsi.isFloodRiskPresent ? Color.red.opacity(0.9) : Color.cyan.opacity(0.85),
                            style: StrokeStyle(lineWidth: 1.5, dash: [4, 4])
                        )

                    // Dere üzerindeki kesişim rozeti
                    Annotation("Dere Taşkın Koridoru", coordinate: closest, anchor: .center) {
                        HStack(spacing: 3.5) {
                            Image(systemName: "water.waves")
                                .font(.system(size: 8.5, weight: .bold))
                                .foregroundStyle(.white)
                            Text("\(dsi.nearestStreamName ?? "Dere Yatağı") · \(Int(distM))m (50m Taşkın Bandı)")
                                .font(.system(size: 8.5, weight: .heavy))
                                .foregroundStyle(.white)
                        }
                        .padding(.horizontal, 6)
                        .padding(.vertical, 3)
                        .background(
                            Capsule()
                                .fill(dsi.isFloodRiskPresent ? Color.red.opacity(0.92) : Color.cyan.opacity(0.88))
                        )
                        .shadow(color: .black.opacity(0.35), radius: 3)
                    }
                }
            }

            // 2. İçme Suyu Havza Koruma Kuşağı İşareti (Havza içinde veya yakınındaysa)
            if dsi.protectionLevel != .freeZone, let center = dsi.basinCenter {
                Annotation("Su Havzası", coordinate: center, anchor: .bottom) {
                    HStack(spacing: 4) {
                        Image(systemName: dsi.protectionLevel.systemImage)
                            .font(.system(size: 9, weight: .bold))
                            .foregroundStyle(.white)
                        Text("\(dsi.nearestBasinName ?? "Su Havzası") (\(dsi.protectionLevel.shortLabel))")
                            .font(.system(size: 8.5, weight: .bold))
                            .foregroundStyle(.white)
                    }
                    .padding(.horizontal, 7)
                    .padding(.vertical, 3.5)
                    .background(dsi.protectionLevel.color.opacity(0.88), in: Capsule())
                    .shadow(color: .black.opacity(0.3), radius: 3)
                }
            }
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

    // MARK: - Harita Kontrolleri (Katman Araç Çubuğu ve Konum Butonu)

    private var mapControls: some View {
        HStack(alignment: .bottom) {
            MapLayerToolbar(
                activeOverlays: $viewModel.activeOverlays,
                mapBaseStyle: $viewModel.mapBaseStyle,
                budgetFilterEnabled: Binding(
                    get: { viewModel.budgetFilterEnabled },
                    set: { viewModel.setBudgetFilter(enabled: $0) }
                ),
                budgetThresholdPerM2: Binding(
                    get: { viewModel.budgetThresholdPerM2 },
                    set: { viewModel.setBudgetFilter(enabled: viewModel.budgetFilterEnabled, threshold: $0) }
                )
            )

            Spacer(minLength: 0)

            // Sağ alt: Güneş / Gölge Çubuğu Açma Butonu ve Konumuma Dön Butonu
            VStack(alignment: .trailing, spacing: 10) {
                Button {
                    withAnimation(.spring(response: 0.35, dampingFraction: 0.8)) {
                        isShadowPanelExpanded.toggle()
                        if isShadowPanelExpanded {
                            viewModel.updateShadow(hour: viewModel.shadowHour)
                        }
                    }
                } label: {
                    Image(systemName: isShadowPanelExpanded ? "sun.max.fill" : "sun.max")
                        .font(.title3)
                        .foregroundStyle(Color("AccentOrange"))
                        .padding(12)
                        .background(.ultraThinMaterial, in: Circle())
                        .shadow(radius: 2)
                }
                .accessibilityLabel("Gölge Analizini Aç/Kapat")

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
                .accessibilityIdentifier("explore.recenter")
            }
        }
        .frame(maxWidth: .infinity, alignment: .bottomTrailing)
    }


    /// İlk keşif: GPS konumu; yoksa nazik uyarı (Kadıköy / sabit şehir yok).
    private func runFirstDiscoverTour() async {
        await viewModel.startLocationTracking()
        for _ in 0..<8 {
            if viewModel.userOverrideActive {
                hasCompletedDiscoverTour = true
                return
            }
            if await viewModel.recenterToUserIfAvailable() {
                presentInfoSheet()
                hasCompletedDiscoverTour = true
                return
            }
            try? await Task.sleep(nanoseconds: 350_000_000)
        }
        if viewModel.userOverrideActive {
            hasCompletedDiscoverTour = true
            return
        }
        showLocationTourPrompt = true
    }

    private func yieldBandColor(_ yieldPercent: Double) -> Color {
        Color(RentalYieldAnalyzer.colorBand(for: yieldPercent))
    }

    @ViewBuilder
    private var addressSearchBar: some View {
        ZStack(alignment: .bottom) {
            // Sonuçlar TextField’ın ÜSTÜNDE float — alanın boyu değişmesin, klavye/odak kaçmasın.
            if !addressSearch.hits.isEmpty {
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 0) {
                        ForEach(addressSearch.hits) { hit in
                            Button {
                                isSearchFocused = false
                                Task { await openHit(hit) }
                            } label: {
                                // Konum ayırıcı her zaman başlıkta — ikincil renk/contrast sorununa bağlı kör seçim olmasın.
                                VStack(alignment: .leading, spacing: 4) {
                                    Text(hit.title)
                                        .font(.subheadline.weight(.semibold))
                                        .foregroundStyle(.primary)
                                        .frame(maxWidth: .infinity, alignment: .leading)
                                        .multilineTextAlignment(.leading)
                                    Text(hit.listLocationLabel)
                                        .font(.caption.weight(.semibold))
                                        .foregroundStyle(Color("AccentOrange"))
                                        .frame(maxWidth: .infinity, alignment: .leading)
                                        .lineLimit(2)
                                        .fixedSize(horizontal: false, vertical: true)
                                }
                                .padding(.horizontal, 12)
                                .padding(.vertical, 10)
                                .contentShape(Rectangle())
                                .accessibilityLabel("\(hit.title), \(hit.listLocationLabel)")
                            }
                            .buttonStyle(.plain)
                            if hit.id != addressSearch.hits.last?.id {
                                Divider().padding(.leading, 12)
                            }
                        }
                    }
                }
                .frame(maxHeight: 320)
                .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 12))
                .overlay(
                    RoundedRectangle(cornerRadius: 12)
                        .stroke(Color.primary.opacity(0.06), lineWidth: 1)
                )
                .shadow(color: .black.opacity(0.12), radius: 8, y: 2)
                .clipped()
                .padding(.bottom, 56)
                .allowsHitTesting(true)
            }

            HStack(spacing: 8) {
                Image(systemName: "magnifyingglass")
                    .foregroundStyle(.secondary)
                TextField("Mahalle, ilçe veya sokak ara", text: $searchText)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled(true)
                    .focused($isSearchFocused)
                    .accessibilityIdentifier("explore.search")
                    .onChange(of: searchText) { _, newValue in
                        addressSearch.update(query: newValue, region: viewModel.region)
                    }
                    .onChange(of: isSearchFocused) { _, focused in
                        addressSearch.isEditing = focused
                    }
                    .onSubmit {
                        isSearchFocused = false
                        Task { await searchAndOpenFirstMatch() }
                    }
                if !searchText.isEmpty {
                    Button {
                        dismissAddressSearch()
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                            .foregroundStyle(.secondary)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Aramayı temizle")
                }
            }
            .padding(12)
            .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 12))
        }
    }

    private func dismissAddressSearch() {
        searchText = ""
        addressSearch.clear()
        isSearchFocused = false
    }

    private func openHit(_ hit: AddressSearchHit) async {
        if let coordinate = hit.coordinate {
            searchText = hit.title
            addressSearch.clear()
            await viewModel.handlePendingCoordinate(coordinate)
            presentInfoSheet()
            return
        }
        if case .mapKit(let completion) = hit.source {
            await openCompletion(completion)
        }
    }

    private func openCompletion(_ completion: MKLocalSearchCompletion) async {
        let request = MKLocalSearch.Request(completion: completion)
        request.region = viewModel.region
        request.resultTypes = [.address, .pointOfInterest]
        do {
            let response = try await MKLocalSearch(request: request).start()
            if let item = preferredMapItem(in: response.mapItems),
               let coordinate = optionalCoordinate(of: item) {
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

        if let first = addressSearch.hits.first {
            await openHit(first)
            return
        }

        let local = AddressSearchService.localHits(matching: query, limit: 1)
        if let hit = local.first, let coordinate = hit.coordinate {
            addressSearch.clear()
            await viewModel.handlePendingCoordinate(coordinate)
            presentInfoSheet()
            return
        }

        for variant in AddressSearchService.expandedNaturalLanguageQueries(for: query) {
            let request = MKLocalSearch.Request()
            request.naturalLanguageQuery = variant
            request.resultTypes = [.address, .pointOfInterest]
            request.region = AddressSearchService.turkeyRegion
            do {
                let response = try await MKLocalSearch(request: request).start()
                if let item = preferredMapItem(in: response.mapItems),
                   let coordinate = optionalCoordinate(of: item) {
                    addressSearch.clear()
                    await viewModel.handlePendingCoordinate(coordinate)
                    presentInfoSheet()
                    return
                }
            } catch {
                continue
            }
        }

        // Son çare: geocoder
        do {
            let marks = try await geocodeTurkey(query)
            if let coordinate = marks.first?.location?.coordinate {
                addressSearch.clear()
                await viewModel.handlePendingCoordinate(coordinate)
                presentInfoSheet()
                return
            }
        } catch {}

        viewModel.errorMessage = "Adres veya mahalle bulunamadı. İlçe adı ekleyerek tekrar deneyin."
    }

    private func geocodeTurkey(_ query: String) async throws -> [CLPlacemark] {
        let geocoder = CLGeocoder()
        return try await withCheckedThrowingContinuation { continuation in
            geocoder.geocodeAddressString("\(query), Türkiye") { marks, error in
                if let error {
                    continuation.resume(throwing: error)
                } else {
                    continuation.resume(returning: marks ?? [])
                }
            }
        }
    }

    private func preferredMapItem(in items: [MKMapItem]) -> MKMapItem? {
        let turkeyHints = ["türkiye", "turkey", "tr"]
        let turkish = items.first { item in
            let blob = [
                item.placemark.country,
                item.placemark.countryCode,
                item.placemark.locality,
                item.placemark.administrativeArea,
                item.name
            ]
            .compactMap { $0?.lowercased() }
            .joined(separator: " ")
            return turkeyHints.contains(where: { blob.contains($0) })
                || item.placemark.countryCode?.uppercased() == "TR"
        }
        return turkish ?? items.first
    }

    private func optionalCoordinate(of item: MKMapItem) -> CLLocationCoordinate2D? {
        let c = item.placemark.coordinate
        guard CLLocationCoordinate2DIsValid(c) else { return nil }
        return c
    }
}

@MainActor
private final class AddressSearchModel: NSObject, ObservableObject, MKLocalSearchCompleterDelegate {
    @Published var hits: [AddressSearchHit] = []

    var isActive: Bool { !hits.isEmpty || isEditing }

    /// TextField odaktayken kontroller soluklaşsın; sonuç gelmese de.
    var isEditing = false

    private let completer = MKLocalSearchCompleter()
    private var mapKitBuffer: [MKLocalSearchCompletion] = []
    private var lastQuery = ""
    private var rebuildGeneration = 0

    override init() {
        super.init()
        completer.delegate = self
        // Adres + sokak tamamlayıcı; POI ile karışmasın diye adres öncelikli.
        completer.resultTypes = [.address, .pointOfInterest]
        completer.region = AddressSearchService.turkeyRegion
        SettlementReferenceStore.preloadSearchIndex()
    }

    func update(query: String, region: MKCoordinateRegion) {
        let text = query.trimmingCharacters(in: .whitespacesAndNewlines)
        lastQuery = text
        if text.count < 2 {
            hits = []
            mapKitBuffer = []
            completer.queryFragment = ""
            return
        }

        // Sokak/adres yazımında görünür bölgeye yanlı; genel mahalle aramasında Türkiye.
        if AddressSearchService.looksLikeStreetQuery(text) {
            completer.region = region
            completer.resultTypes = [.address]
        } else {
            let span = max(region.span.latitudeDelta, region.span.longitudeDelta)
            completer.region = span < 6 ? region : AddressSearchService.turkeyRegion
            completer.resultTypes = [.address, .pointOfInterest]
        }
        completer.queryFragment = text

        scheduleRebuild()
    }

    func clear() {
        hits = []
        mapKitBuffer = []
        lastQuery = ""
        isEditing = false
        completer.queryFragment = ""
        rebuildGeneration += 1
    }

    func completerDidUpdateResults(_ completer: MKLocalSearchCompleter) {
        mapKitBuffer = completer.results
        scheduleRebuild()
    }

    func completer(_ completer: MKLocalSearchCompleter, didFailWithError error: Error) {
        mapKitBuffer = []
        scheduleRebuild()
    }

    private func scheduleRebuild() {
        rebuildGeneration += 1
        let generation = rebuildGeneration
        let query = lastQuery
        let mapKitSnapshot = mapKitBuffer
        guard query.count >= 2 else {
            hits = []
            return
        }

        Task { @MainActor in
            try? await Task.sleep(nanoseconds: 80_000_000)
            guard generation == rebuildGeneration, lastQuery == query else { return }

            // Yerel tarama ana thread dışında — yazmayı kilitlemesin.
            var local = await Task.detached(priority: .userInitiated) {
                AddressSearchService.localHits(matching: query, limit: 40)
            }.value

            // İndeks ilk açılışta henüz hazır değilse bekle ve tekrar dene.
            if local.isEmpty {
                SettlementReferenceStore.preloadSearchIndex()
                for _ in 0..<8 {
                    try? await Task.sleep(nanoseconds: 250_000_000)
                    guard generation == rebuildGeneration, lastQuery == query else { return }
                    local = await Task.detached(priority: .userInitiated) {
                        AddressSearchService.localHits(matching: query, limit: 40)
                    }.value
                    if !local.isEmpty { break }
                }
            }

            guard generation == rebuildGeneration, lastQuery == query else { return }
            let mapKit = AddressSearchService.rankedMapKitHits(from: mapKitSnapshot, query: query, limit: 10)
            hits = AddressSearchService.merge(local: local, mapKit: mapKit, query: query, limit: 40)
        }
    }
}

private func resolvedMapStyle(for base: MapBaseStyle) -> MapStyle {
    switch base {
    case .standard:
        .standard(elevation: .realistic)
    case .terrain:
        .hybrid(elevation: .realistic, pointsOfInterest: .excludingAll, showsTraffic: false)
    case .satellite:
        .imagery(elevation: .realistic)
    case .hybrid:
        .hybrid(elevation: .realistic)
    }
}

/// Harita pin görünümü.
/// Harita pin görünümü — 3D hedef seçici tasarımı.
struct PinView: View {
    let pin: MapPin

    var body: some View {
        Target3DSelectorView(
            title: pin.title,
            isSelected: true
        )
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
