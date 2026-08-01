// MIT License
// Copyright (c) 2025 Sinan Nergiz — Lokus

import Foundation

/// Lokus fiyat metodolojisi — yalnızca yasal ve lisanslı kaynaklar.
enum LegalPriceAttribution {
    static let estimateDisclaimer =
        "Lokus fiyatları TCMB EVDS (asgari taban), belediye rayiç cetveli, prestij bölgesi piyasa referansları " +
        "(TCMB + TÜFE + döviz karışımıyla ölçeklenir) ve resmi endekslerden türetilir; " +
        "piyasa satış fiyatı veya resmi ekspertiz değildir."

    static let marketplaceCompareDisclaimer =
        "Lokus ilan sitesi verisi çekmez, saklamaz veya yeniden satmaz. " +
        "Güncel piyasa fiyatını görmek için aşağıdaki bağlantılarla ilgili sitelerde kendi aramanızı yapın."

    static let userCalibrationHint =
        "Sahibinden veya Emlakjet'te gördüğünüz ilan fiyatlarına göre ±%20 kalibrasyon yapabilirsiniz; " +
        "bu veriler yalnızca cihazınızda saklanır. Kalibrasyon etkin tabanın " +
        "(TCMB il ortancası ve varsa ölçeklenmiş prestij tabanı) altına inemez."

    static let corporateApiNote =
        "Kurumsal emlak API (EİDS) lisansı ile piyasa medyanı doğrudan entegre edilebilir; " +
        "bireysel uygulamalarda otomatik ilan taraması desteklenmez."

    static let disclaimerPriceParagraph =
        "Fiyat tahminleri TCMB (asgari), belediye rayiç cetveli ve prestij referanslarından üretilir. " +
        "Prestij rakamları sabit snapshot’tır; zaman içinde TCMB konut endeksi, TÜFE ve USD/TRY " +
        "ağırlıklı karışımla ölçeklenir (varsayılan %60 / %25 / %15; çarpan ≥ 1). " +
        "Güncel ilan fiyatları için uygulama sizi harici emlak sitelerine yönlendirir; " +
        "Lokus bu sitelerden otomatik veri toplamaz."

    static let officialSources: [String] = [
        "TCMB EVDS — konut birim fiyat endeksi (asgari taban + ölçek bileşeni)",
        "Piyasa prestij tabanı (Endeksa/EVA mid-stock × TCMB+TÜFE+USD)",
        "Belediye rayiç cetveli (konut m² eşdeğeri + arsa m² resmi değer)",
        "Lokus ilçe endeksi (TCMB × lokasyon profili)",
        "Yerleşim referans ortalaması (resmi endeks türevi)",
    ]
}
