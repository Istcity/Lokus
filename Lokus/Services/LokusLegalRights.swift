// MIT License
// Copyright (c) 2025 Sinan Nergiz — Lokus

import Foundation

/// Uygulama içi fikri mülkiyet, kullanım koşulları ve copyright metinleri.
enum LokusLegalRights {
    static let brandName = "LOKUS"
    static let publisherName = "LOKUS app"

    static var copyrightLine: String {
        let year = Calendar.current.component(.year, from: Date())
        return "© \(year) \(brandName). Tüm hakları saklıdır."
    }

    static let shortRightsLine =
        "Lokus yazılımı, metodolojisi, skorlama ve fiyat motoru ticari sır ve telif hakkına tabidir. " +
        "Kaynak kod, algoritma veya raporların izinsiz kopyalanması, white-label edilmesi veya yeniden satılması yasaktır."

    static let pdfFooterNotice =
        "Bu belge Lokus tarafından üretilmiştir. © LOKUS — bilgilendirme amaçlıdır; resmi ekspertiz / tapu / çap yerine geçmez. " +
        "Yeniden satış, markasız kullanım veya üçüncü tarafa ürün olarak sunulması Lokus lisansı gerektirir."

    static let reportRedistributionClause =
        "RAPOR LİSANSI: Kullanıcı kendi değerlendirmesi için paylaşabilir. " +
        "Raporu ticari ürün olarak yeniden paketlemek, Lokus markasını çıkarmak veya rakip ürünlerde kullanmak yasaktır."

    static let methodologyNotice =
        "Fiyat ve Lokus Skoru metodolojisi (TCMB tabanı, prestij referansları, TCMB+TÜFE+döviz ölçekleme, ilçe endeksi) " +
        "Lokus’a aittir; tersine mühendislik veya birebir kopyalama yasaktır."

    static let termsSummary =
        "Uygulamayı kullanarak Lokus Kullanım Koşulları’nı kabul etmiş sayılırsınız. " +
        "Veriler bilgilendirme amaçlıdır; yatırım kararlarından Lokus sorumlu tutulamaz."

    /// Tam metin — profil ve açılışta gösterilir.
    static let termsOfUseFull: String = """
    LOKUS KULLANIM KOŞULLARI

    1. TARAFLAR
    Bu koşullar, \(publisherName) (“Lokus”) ile uygulamayı kullanan kişi (“Kullanıcı”) arasındadır.

    2. HİZMETİN NİTELİĞİ
    Lokus; bölgesel emlak analizi, fiyat referansı, harita katmanları ve belge taslakları sunar.
    Sunulan hiçbir çıktı resmi imar belgesi, tapu kaydı, ekspertiz raporu veya yatırım tavsiyesi değildir.

    3. FİKRİ MÜLKİYET
    Uygulama yazılımı, arayüz, logo, marka (LOKUS), PDF şablonları, Lokus Skoru ve fiyat analiz motoru
    (ilçe endeksi, prestij referansları, TCMB + enflasyon + döviz ölçekleme modeli dahil) Lokus’a aittir.
    İzinsiz kopyalama, değiştirme, reverse engineering, white-label veya yeniden satış yasaktır.

    4. RAPOR VE PDF KULLANIMI
    Premium ile üretilen raporlar kişisel / iç değerlendirme amacıyla paylaşılabilir.
    Raporun Lokus markası ve copyright bilgisi kaldırılamaz.
    Raporların üçüncü tarafa ticari ürün olarak satılması veya başka uygulamada birebir kullanılması için yazılı lisans gerekir.

    5. VERİ KAYNAKLARI
    TCMB EVDS, belediye rayiç ve kamuya açık endeksler kaynak sahiplerinin koşullarına tabidir.
    Lokus bu ham verilerin sahibi değildir; türettiği metodoloji ve sunum korumaya tabidir.

    6. SORUMLULUK SINIRI
    Analiz sonuçlarına dayalı kararlardan doğan zararlardan Lokus sorumlu tutulamaz.
    Kullanıcı resmi kurum belgelerini ayrıca teyit etmekle yükümlüdür.

    7. KİŞİSEL VERİLER
    Konum ve kullanım verileri gizlilik politikasına ve KVKK’ya uygun işlenir; konum satılmaz.

    8. DEĞİŞİKLİKLER
    Lokus bu koşulları güncelleyebilir. Güncel metin uygulama içinde yayımlanır.

    9. İLETİŞİM
    Geliştirici: \(publisherName)
    """

    static let privacySummary =
        "Lokus konumunuzu yalnızca seçtiğiniz bölge analizi, harita ve ilgili servisler için kullanır. " +
        "Konum verisi satılmaz. Ayrıntılar Gizlilik ve Yasal bölümündedir."

    /// Apple standart EULA — App Store abonelik metadata / açıklama için zorunlu bağlantı.
    static let appleStandardEULA = URL(string: "https://www.apple.com/legal/internet-services/itunes/dev/stdeula/")!

    /// App Store açıklamasına yapıştırılacak EULA satırı (Apple 2.1 / subscription metadata).
    static let appStoreDescriptionEULALine =
        "Terms of Use (EULA): https://www.apple.com/legal/internet-services/itunes/dev/stdeula/"
}
