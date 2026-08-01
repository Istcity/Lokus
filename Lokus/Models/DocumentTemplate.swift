// MIT License
// Copyright (c) 2025 Sinan Nergiz — Lokus

import Foundation

/// Resmi başvuru dilekçeleri ve emlak/arsa işlem sözleşmeleri.
enum DocumentType: String, CaseIterable, Identifiable {
    case imarDurumu = "İmar Durumu (Çap) Belgesi Talep Dilekçesi"
    case tapuBilgisi = "Tapu Kayıt Örneği Talep Dilekçesi"
    case tapuSerh = "Şerh, Beyan ve Takyidat Sorgusu Dilekçesi"
    case kadastro = "Kadastro / Sınır Tespiti Talep Dilekçesi"
    case ifrazTevhid = "İfraz / Tevhid Başvuru Dilekçesi"
    case cinsTashihi = "Cins Tashihi Talep Dilekçesi"
    case ruhsatEvrak = "Yapı Ruhsatı Başvurusu ve Evrak Beyanı"
    case iskanTalep = "Yapı Kullanma İzin Belgesi (İskan) Talep Dilekçesi"
    case yolIstirak = "Yol İştirak Payı Bilgi ve Tahakkuk Talep Dilekçesi"
    case abonelikTalep = "Geçici Su ve Elektrik Abonelik Talep Dilekçesi"
    case katKarsiligi = "Kat Karşılığı İnşaat Sözleşmesi"
    case arsaSatis = "Arsa / Arazi Satış Sözleşmesi"
    case satisVaadi = "Gayrimenkul Satış Vaadi Sözleşmesi"
    case taksim = "Taksim / Paylı Mülkiyet Paylaşım Sözleşmesi"
    case feragat = "Hak Feragatnamesi"
    case kiraSozlesmesi = "Konut Kira Sözleşmesi"

    var id: String { rawValue }

    var shortInfo: String {
        switch self {
        case .imarDurumu:
            return "Belediyeye hitaben imar durumu (çap) belgesi istemek için resmi dilekçe."
        case .tapuBilgisi:
            return "Tapu müdürlüğünden güncel tapu kayıt örneği talep dilekçesi."
        case .tapuSerh:
            return "Şerh, beyan, ipotek ve diğer takyidatlara ilişkin resmi sorgu dilekçesi."
        case .kadastro:
            return "Kadastro müdürlüğüne sınır / pafta / teknik tespit talebi."
        case .ifrazTevhid:
            return "Parsel ifrazı veya tevhidi için belediye imar başvuru dilekçesi."
        case .cinsTashihi:
            return "Tapuda cins (arsa, arazi, bina vb.) tashihi talep dilekçesi."
        case .ruhsatEvrak:
            return "Yapı ruhsatı başvurusu dilekçesi ve ekli evrak beyan listesi."
        case .iskanTalep:
            return "Yapı kullanma izin belgesi (iskan) için resmi talep dilekçesi."
        case .yolIstirak:
            return "Yol iştirak payı borcu / tahakkuk bilgisi talep dilekçesi."
        case .abonelikTalep:
            return "İnşaat süresi için geçici su-elektrik abonelik dilekçesi."
        case .katKarsiligi:
            return "Arsa sahibi–yüklenici kat karşılığı inşaat sözleşmesi (kapsamlı maddeler)."
        case .arsaSatis:
            return "Arsa/arazi satışına ilişkin taraflar arası satış sözleşmesi."
        case .satisVaadi:
            return "Tapu öncesi satış vaadi sözleşmesi (TBK / uygulama kuralları)."
        case .taksim:
            return "Paylı mülkiyette taksim ve kullanıma özgüleme sözleşmesi."
        case .feragat:
            return "Hak, alacak veya talep feragatnamesi."
        case .kiraSozlesmesi:
            return "6098 sayılı TBK’ya uygun kapsamlı konut kira sözleşmesi."
        }
    }

    var recipient: String {
        switch self {
        case .imarDurumu:
            return "İlgili Belediye Başkanlığı"
        case .tapuBilgisi, .tapuSerh, .cinsTashihi:
            return "İlgili Tapu Müdürlüğü"
        case .kadastro:
            return "İlgili Kadastro Müdürlüğü"
        case .ifrazTevhid, .ruhsatEvrak, .iskanTalep, .yolIstirak:
            return "İlgili Belediye İmar ve Şehircilik Müdürlüğü"
        case .abonelikTalep:
            return "İlgili Elektrik / Su Dağıtım ve Abonelik Birimi"
        case .katKarsiligi, .arsaSatis, .satisVaadi, .taksim, .feragat, .kiraSozlesmesi:
            return "Taraflar"
        }
    }

    var requiresRentalDetails: Bool {
        self == .kiraSozlesmesi
    }

    var isPetition: Bool {
        switch self {
        case .katKarsiligi, .arsaSatis, .satisVaadi, .taksim, .feragat, .kiraSozlesmesi:
            return false
        default:
            return true
        }
    }
}

/// Kira sözleşmesi tarafları ve mali şartlar.
struct RentalContractDetails {
    var landlordName: String = ""
    var landlordID: String = ""
    var landlordAddress: String = ""
    var tenantName: String = ""
    var tenantID: String = ""
    var tenantAddress: String = ""
    var propertyDescription: String = ""
    var monthlyRent: String = ""
    var deposit: String = ""
    var leaseStart: String = ""
    var leaseEnd: String = ""
    var paymentDay: String = "5"
    var duesResponsibility: String = "Kiracı"
    var usagePurpose: String = "Konut"
}

/// Kullanıcının belgeye yazılacak kişisel bilgileri.
struct DocumentUserInfo {
    var fullName: String
    var address: String
    var parcelInfo: String
    var date: Date
    var rental: RentalContractDetails?

    var formattedDate: String {
        date.formatted(date: .long, time: .omitted)
    }
}

/// Resmi dilekçe ve sözleşme metin üreticisi.
struct DocumentTemplate {
    let type: DocumentType

    func renderedText(userInfo: DocumentUserInfo) -> String {
        switch type {
        case .imarDurumu: return imarDurumu(userInfo)
        case .tapuBilgisi: return tapuBilgisi(userInfo)
        case .tapuSerh: return tapuSerh(userInfo)
        case .kadastro: return kadastro(userInfo)
        case .ifrazTevhid: return ifrazTevhid(userInfo)
        case .cinsTashihi: return cinsTashihi(userInfo)
        case .ruhsatEvrak: return ruhsatEvrak(userInfo)
        case .iskanTalep: return iskanTalep(userInfo)
        case .yolIstirak: return yolIstirak(userInfo)
        case .abonelikTalep: return abonelikTalep(userInfo)
        case .katKarsiligi: return katKarsiligi(userInfo)
        case .arsaSatis: return arsaSatis(userInfo)
        case .satisVaadi: return satisVaadi(userInfo)
        case .taksim: return taksim(userInfo)
        case .feragat: return feragat(userInfo)
        case .kiraSozlesmesi: return kiraSozlesmesi(userInfo)
        }
    }

    // MARK: - Dilekçeler

    private func imarDurumu(_ u: DocumentUserInfo) -> String {
        petition(
            userInfo: u,
            subject: "İmar Durumu (Çap) Belgesi Verilmesi Hk.",
            body: """
            Yukarıda açık adresi ve parsele ilişkin bilgileri yazılı taşınmazda, mülkiyet / zilyetlik / yetki çerçevesinde işlem yapmak üzere;

            1) Güncel imar durumu belgesinin (çap),
            2) Parselin imar planı işlevi, yapılaşma koşulları (TAKS, KAKS / emsal, yükseklik, çekme mesafeleri vb.) ile ilgili bilgilerin,
            3) Varsa plan notları ve özel hükümlerin

            tarafıma / yetkili vekile teslim edilmesini;

            3194 sayılı İmar Kanunu ve ilgili yönetmelikler ile Belediyenizin uyguladığı usuller çerçevesinde gereğinin yapılmasını saygılarımla arz ederim.
            """
        )
    }

    private func tapuBilgisi(_ u: DocumentUserInfo) -> String {
        petition(
            userInfo: u,
            subject: "Tapu Kayıt Örneği Verilmesi Hk.",
            body: """
            Yukarıda belirtilen taşınmaza ait tapu sicilindeki güncel kaydın örneğinin (malik, pay, yüzölçümü, nitelik, irtifak, şerh ve beyanlar dahil) tarafıma verilmesini;

            4721 sayılı Türk Medeni Kanunu, Tapu Kanunu ve ilgili mevzuat uyarınca gereğinin yapılmasını saygılarımla arz ve talep ederim.
            """
        )
    }

    private func tapuSerh(_ u: DocumentUserInfo) -> String {
        petition(
            userInfo: u,
            subject: "Şerh, Beyan, İpotek ve Takyidat Sorgusu Hk.",
            body: """
            Yukarıda belirtilen taşınmazın tapu sicilinde;

            — şerhler,
            — beyanlar,
            — ipotek ve rehin kayıtları,
            — haciz, tedbir ve diğer takyidatlar,
            — satış vaadi, önalım, kira şerhi vb. haklar

            bulunup bulunmadığına ilişkin güncel bilginin / belgenin tarafıma verilmesini;

            Tapu Sicil Tüzüğü ve ilgili mevzuat uyarınca gereğinin yapılmasını saygılarımla arz ederim.
            """
        )
    }

    private func kadastro(_ u: DocumentUserInfo) -> String {
        petition(
            userInfo: u,
            subject: "Kadastro Durumu, Pafta / Ada Bilgisi ve Sınır Tespiti Hk.",
            body: """
            Yukarıda yazılı parsele ilişkin;

            1) Kadastro durumu ve pafta / ada bilgilerinin,
            2) Sınır, komşu ve ölçü noktalarına dair mevcut kadastro verilerinin,
            3) Gerekli görülmesi halinde yerinde sınır tespiti / röleve işleminin

            tarafıma bildirilmesi ve ilgili teknik belgenin düzenlenmesini;

            3402 sayılı Kadastro Kanunu ve ilgili yönetmelikler çerçevesinde gereğinin yapılmasını saygılarımla arz ederim.
            """
        )
    }

    private func ifrazTevhid(_ u: DocumentUserInfo) -> String {
        petition(
            userInfo: u,
            subject: "Parsel İfrazı / Tevhidi Başvurusu Hk.",
            body: """
            Yukarıda belirtilen parsele ilişkin ifraz (bölme) / tevhid (birleştirme) işleminin imar planı ve mevzuata uygunluk yönünden incelenerek;

            1) Gerekli teknik şartların bildirilmesi,
            2) Başvuru dosyasının oluşturulması,
            3) Yetkili birimlerce onay sürecinin başlatılması

            hususlarında gereğinin yapılmasını;

            3194 sayılı İmar Kanunu, Plansız Alanlar Yönetmeliği / Planlı Alanlar İmar Yönetmeliği ve Belediyenizin usulleri uyarınca saygılarımla arz ederim.

            Talep türü (işaretleyiniz):  [ ] İfraz    [ ] Tevhid
            """
        )
    }

    private func cinsTashihi(_ u: DocumentUserInfo) -> String {
        petition(
            userInfo: u,
            subject: "Tapu Sicilinde Cins Tashihi Hk.",
            body: """
            Yukarıda belirtilen taşınmazın tapu sicilindeki cinsinin, fiili kullanıma ve yapı/vaziyet durumuna uygun şekilde tashih edilmesini;

            gerekli keşif, rapor ve kurum görüşlerinin tamamlanması ile sicil düzeltmesinin yapılmasını;

            Türk Medeni Kanunu, Tapu Kanunu ve ilgili yönetmelikler uyarınca saygılarımla arz ve talep ederim.

            Talep edilen yeni cins (doldurunuz): _______________________________
            """
        )
    }

    private func ruhsatEvrak(_ u: DocumentUserInfo) -> String {
        """
        \(type.recipient)
        Tarih: \(u.formattedDate)

        Konu: Yapı Ruhsatı Başvurusu ve Evrak Beyanı Hk.

        Sayın Yetkili,

        Aşağıda bilgileri yazılı taşınmazda yapı ruhsatı (inşaat ruhsatı) alınması amacıyla başvuruda bulunuyorum.

        BAŞVURU SAHİBİ
        Ad Soyad / Unvan: \(u.fullName)
        Tebligat Adresi: \(u.address)
        Taşınmaz: \(u.parcelInfo)

        EK BEYAN EDİLEN EVRAKLAR
        1. Tapu senedi veya tapu kayıt örneği
        2. Güncel imar durumu belgesi (çap)
        3. Onaylı mimari proje ve uygulama projeleri
        4. Statik (betonarme) proje ve hesap raporu
        5. Elektrik ve mekanik tesisat projeleri
        6. Zemin ve temel etüt raporu
        7. Yapı denetim kuruluşu sözleşmesi
        8. Zorunlu sigorta poliçeleri
        9. Harç ve ücret ödeme belgesi / taahhüdü
        10. Kimlik fotokopisi / yetki belgesi (varsa vekâletname)
        11. Malikler / paydaşlar muvafakati (paylı ise)
        12. Belediyenizin istediği diğer ek belgeler

        3194 sayılı İmar Kanunu ve yapı ruhsatına dair yönetmelikler çerçevesinde başvurumun kabulü ile ruhsat işlemlerinin yürütülmesini saygılarımla arz ederim.

        Ad Soyad: \(u.fullName)
        İmza: ____________________
        """
    }

    private func iskanTalep(_ u: DocumentUserInfo) -> String {
        petition(
            userInfo: u,
            subject: "Yapı Kullanma İzin Belgesi (İskan) Verilmesi Hk.",
            body: """
            Yukarıda belirtilen parsele ait yapıda / bağımsız bölümlerde yapı kullanma izin belgesi (iskan) alınması amacıyla;

            1) Gerekli kontrollerin ve kurum görüşlerinin tamamlanması,
            2) Ruhsat ve proje uygunluğunun incelenmesi,
            3) Yapı kullanma izin belgesinin düzenlenmesi

            hususlarında gereğinin yapılmasını;

            3194 sayılı İmar Kanunu ve ilgili yönetmelikler uyarınca saygılarımla arz ederim.

            Ruhsat No / Tarihi (varsa): _______________________________
            """
        )
    }

    private func yolIstirak(_ u: DocumentUserInfo) -> String {
        petition(
            userInfo: u,
            subject: "Yol İştirak Payı Bilgisi ve Tahakkuk Durumu Hk.",
            body: """
            Yukarıda yazılı taşınmaz için yol iştirak payı, katılım bedeli veya benzeri kamulaştırma / imar uygulaması kaynaklı borç, tahakkuk ve ödeme durumu hakkında;

            1) Güncel borç / tahakkuk bilgisi,
            2) Hesaplama dayanağı ve dönem,
            3) Ödeme yeri ve usulü

            bilgisinin tarafıma yazılı olarak verilmesini saygılarımla arz ederim.
            """
        )
    }

    private func abonelikTalep(_ u: DocumentUserInfo) -> String {
        petition(
            userInfo: u,
            subject: "İnşaat Süresi İçin Geçici Su ve Elektrik Aboneliği Hk.",
            body: """
            Yukarıda belirtilen parsele ilişkin inşaat / şantiye faaliyetleri için geçici süreyle su ve elektrik aboneliği tanınmasını;

            1) Gerekli teknik şartların ve depozito / güvence bedelinin bildirilmesi,
            2) Abonelik sözleşmesinin düzenlenmesi,
            3) Geçici bağlantının yapılması

            hususlarında kurumunuz mevzuatı ve uygulama esasları çerçevesinde gereğinin yapılmasını saygılarımla arz ederim.

            Talep edilen abonelik:  [ ] Elektrik    [ ] Su    [ ] Her ikisi
            Tahmini kullanım süresi: ____ ay
            """
        )
    }

    // MARK: - Sözleşmeler

    private func katKarsiligi(_ u: DocumentUserInfo) -> String {
        """
        KAT KARŞILIĞI İNŞAAT SÖZLEŞMESİ
        (Arsa Payı Karşılığı İnşaat)

        Sözleşme Tarihi: \(u.formattedDate)
        Düzenleme Yeri: ________________

        MADDE 1 — TARAFLAR
        1.1. Arsa Sahibi / Malik(ler): \(u.fullName)
             T.C. / Vergi No: ________________
             Tebligat Adresi: \(u.address)
             Telefon / E-posta: ________________
             (Paylı mülkiyette tüm paydaşlar ek cetvelde; pay oranları: ____ / ____)

        1.2. Yüklenici (Müteahhit / İnşaat Firması): ________________
             Ticaret Unvanı / Sicil No: ________________
             Vergi Dairesi / No: ________________
             Tebligat Adresi: ________________
             Yetkili temsilci: ________________

        1.3. Tebligat adresi değişiklikleri 7 gün içinde yazılı bildirilir; aksi halde eski adrese yapılan tebligat geçerlidir.

        MADDE 2 — TAŞINMAZIN TANIMI
        2.1. İl / İlçe / Mahalle / Köy: \(u.address)
        2.2. Ada / Parsel / Pafta / Alan: \(u.parcelInfo)
        2.3. Tapu müdürlüğü / cilt–sahife–sıra (varsa): ________________
        2.4. Arsa üzerindeki mevcut yapı / yıkım durumu: ________________
        2.5. Bilinen ipotek, haciz, şerh, irtifak ve takyidatlar:
             ________________________________
             [ ] Takyidat yoktur   [ ] Vardır (yukarıda)

        MADDE 3 — SÖZLEŞMENİN KONUSU VE HUKUKİ DAYANAK
        3.1. İşbu sözleşme; arsa üzerinde kat karşılığı inşaat, bağımsız bölüm paylaşımı ile arsa payı / kat irtifakı / kat mülkiyeti süreçlerine ilişkindir.
        3.2. Taraflar 6098 sayılı TBK, 4721 sayılı TMK, 3194 sayılı İmar Kanunu, Yapı Denetimi mevzuatı, Kat Mülkiyeti Kanunu ve ilgili yönetmeliklere tabidir.
        3.3. Tapuda resmî senet / şerh gereken hallerde kanunun emredici hükümleri saklıdır.

        MADDE 4 — PROJE, RUHSAT VE İMAR
        4.1. İnşaat; onaylı projelere, ruhsat şartlarına ve imar planına uygun yapılır.
        4.2. Esaslı proje tadilatı yazılı mutabakat ve resmi onaylarla yapılır.
        4.3. Ruhsat, yapı denetim, harç, vergi ve zorunlu sigorta aksi kararlaştırılmadıkça yükleniciye aittir.
        4.4. İmar / kamulaştırma / plan değişikliği nedeniyle inşaat yapılamazsa taraflar protokolle haklarını belirler; TBK imkânsızlık hükümleri saklıdır.

        MADDE 5 — ARSANIN TESLİMİ
        5.1. Teslim tarihi: ____ / ____ / ______ — taşınmaz inşaata elverişli ve müdahaleden ari teslim edilir.
        5.2. Teslim tutanağı düzenlenir; zilyetlik ve anahtar tutanakla geçer.
        5.3. Gizli ayıp / sınır ihtilafı 15 gün içinde yazılı bildirilir.

        MADDE 6 — İNŞAAT YÜKÜMLÜLÜĞÜ VE KALİTE
        6.1. Yüklenici işi özenle, tekniğe ve deprem / yangın yönetmeliklerine uygun yapar.
        6.2. Malzeme marka / sınıfı EK-2 teknik şartnamede belirtilir; muadil malzeme yazılı onayla kullanılır.
        6.3. Alt yüklenici kullanılabilir; fiillerinden yüklenici sorumludur.
        6.4. İş sağlığı ve güvenliği yükleniciye aittir.

        MADDE 7 — BAĞIMSIZ BÖLÜM PAYLAŞIMI
        7.1. Arsa sahibi payı: ____ adet / arsa payının ____ %’si (EK-1).
        7.2. Yüklenici payı: ____ adet / arsa payının ____ %’si (EK-1).
        7.3. Ortak alan, otopark, depo ve ticari birimler EK-1’de ayrıntılıdır.
        7.4. Liste değişikliği yalnız yazılı ek protokolle yapılır.

        MADDE 8 — SÜRE, MÜCBİR SEBEP VE GECİKME
        8.1. İnşaat süresi: ruhsat / işe başlama tarihinden ____ ay.
        8.2. Mücbir sebep yazılı ve belgelendirilerek bildirilir; süre buna göre uzar.
        8.3. Kusurlu gecikmede cezai şart: her gün ________________ TL (üst sınır: ____ %).
        8.4. Aşırı gecikme Madde 14 uyarınca fesih sebebi olabilir.

        MADDE 9 — FİNANSMAN, SATIŞ VE TEMİNAT
        9.1. Yüklenici kendi payındaki bağımsız bölümleri satabilir; bedeli inşaata öncelikle tahsis eder.
        9.2. Arsa sahibi satışında yüklenici muvafakati: [ ] Aranır  [ ] Aranmaz.
        9.3. Teminat: [ ] Teminat mektubu ____ TL  [ ] İpotek  [ ] Kefalet  [ ] Diğer: ________
        9.4. Teminat; iskan ve kesin teslimden ____ gün sonra iade edilir (mahsupla).

        MADDE 10 — KAT İRTİFAKI, KAT MÜLKİYETİ VE TAPU
        10.1. Taraflar tapu işlemlerine katılır.
        10.2. Kat irtifakı / kat mülkiyeti masraf paylaşımı: ________________
        10.3. Sözleşmenin tapuya şerhi: [ ] Yapılır  [ ] Yapılmaz. Masraf: ________________

        MADDE 11 — İSKAN, TESLİM VE AYIP
        11.1. İskan alınmadan kesin teslim yapılmaz.
        11.2. Ara teslimler tutanakla kayda geçer; eksik ve ayıplar tespit tutanağına yazılır.
        11.3. Ayıplı ifada TBK ayıp hükümleri uygulanır. Açık ayıp ihbarı: teslimden ____ gün.
        11.4. Yapı denetim yasal sorumluluk süreleri saklıdır.

        MADDE 12 — SİGORTA VE RİSK
        12.1. İnşaat all risk / zorunlu sigortalar yükleniciye aittir.
        12.2. İş kazası ve üçüncü kişi zararlarından yüklenici sorumludur.

        MADDE 13 — DEVİR
        13.1. Yüklenici sözleşme haklarını arsa sahibinin yazılı onayı olmadan devredemez.
        13.2. Arsa devrinde sözleşme yeni malike karşı ileri sürülebilir şekilde düzenlenir / şerh edilir.

        MADDE 14 — FESİH VE SONUÇLARI
        14.1. Esaslı aykırılık, sürenin aşılması, iflas veya inşaatın usulüne aykırı ilerlemesinde yazılı ihtar sonrası fesih mümkündür.
        14.2. Fesihte tamamlanan iş, malzeme ve bağımsız bölüm hakları mahsup / ekspertizle çözülür.
        14.3. Haksız fesihte cezai şart: ________________ TL (TBK m. 179 vd.).

        MADDE 15 — UYUŞMAZLIK VE YETKİ
        15.1. Öncelikle sulh / arabuluculuk denenir.
        15.2. Yetkili mahkeme ve icra daireleri: taşınmazın bulunduğu yer.

        MADDE 16 — YÜRÜRLÜK VE EKLER
        16.1. ____ madde, ____ sayfa, ____ nüsha; taraflarca okunup imzalanmıştır.
        16.2. Ekler: EK-1 Paylaşım listesi, EK-2 Teknik şartname, EK-3 Plan özeti, EK-4 Takyidat belgesi.

        ARSA SAHİBİ                              YÜKLENİCİ
        \(u.fullName)                             ______________________________
        İmza: ______________                     İmza: ______________
        """
    }

    private func arsaSatis(_ u: DocumentUserInfo) -> String {
        """
        ARSA / ARAZİ SATIŞ SÖZLEŞMESİ

        Sözleşme Tarihi: \(u.formattedDate)
        Düzenleme Yeri: ________________

        MADDE 1 — TARAFLAR
        1.1. Satıcı: \(u.fullName)
             T.C. / Vergi No: ________________
             Tebligat Adresi: \(u.address)
             Telefon / E-posta: ________________
             Medeni hâl / ehliyet beyanı: satmaya ehil olduğunu beyan eder.
             (Paylı ise tüm paydaşlar ek cetvelde; muvafakat / temsil belgesi eklenir.)

        1.2. Alıcı: ________________
             T.C. / Vergi No: ________________
             Tebligat Adresi: ________________
             Telefon / E-posta: ________________

        MADDE 2 — TAŞINMAZIN TANIMI
        2.1. Adres / mevki: \(u.address)
        2.2. Ada / Parsel / Pafta / yüzölçümü: \(u.parcelInfo)
        2.3. Nitelik (arsa / tarla / bahçe vb.): ________________
        2.4. Tapu müdürlüğü ve sicil bilgisi: ________________
        2.5. Fiili kullanım ve üzerindeki yapı / ağaç / menkul: ________________
        2.6. Sınır komşuları (biliniyorsa): ________________

        MADDE 3 — KONU VE MÜLKİYETİN GEÇİŞİ
        3.1. Satıcı, tanımlı taşınmazı bedel karşılığında alıcıya satmayı; alıcı satın almayı kabul eder.
        3.2. Mülkiyet, tapuda resmî senet ve tescille geçer (TMK). Bu sözleşme tarafların tapu öncesi irade birliğini belgeler; kanunen resmî şekil zorunlu hallerde tapu işlemi esastır.
        3.3. Tapu randevu / işlem tarihi hedefi: ____ / ____ / ______

        MADDE 4 — SATIŞ BEDELİ VE ÖDEME
        4.1. Satış bedeli: ________________ TL (yazıyla: ________________ Türk Lirası).
        4.2. Ödeme planı:
             — Kapora / peşinat: ________________ TL — tarih: ________ — IBAN: ________
             — Ara ödeme(ler): ________________
             — Kalan bedel: tapuda / ________ tarihinde ________________ TL
        4.3. Ödemeler banka havalesi / EFT ile yapılır; makbuz / dekont ispat aracıdır. Elden ödeme varsa tutanak düzenlenir.
        4.4. Kapora, satış bedeline mahsup edilir. Alıcının kusuruyla satış gerçekleşmezse kapora [ ] iade edilmez / cezai şart sayılır  [ ] kısmen iade  [ ] protokolle belirlenir.
        4.5. Satıcının kusuruyla satış gerçekleşmezse peşinat iade edilir ve varsa cezai şart ödenir: ________________ TL.

        MADDE 5 — BEYAN VE GARANTİLER
        5.1. Satıcı; mülkiyetin kendisine ait olduğunu, satmaya yetkili olduğunu, tapu ve fiili durum hakkında doğru beyanda bulunduğunu kabul eder.
        5.2. Takyidatlar (ipotek, haciz, şerh, irtifak, kira, önalım vb.):
             ________________________________
             [ ] Yoktur  [ ] Vardır — tasfiye sorumlusu: [ ] Satıcı  [ ] Alıcı  [ ] Paylaşılır
        5.3. İmar / yapı / ruhsat durumu hakkında satıcı beyanı: ________________
        5.4. Alıcı; tapu kaydı, çap, imar ve yerinde inceleme yaptığını / yapacağını beyan eder.
        5.5. Ayıba karşı tekeffül: TBK satış hükümleri (m. 219 vd.) saklıdır; bilinen ayıplar: ________________

        MADDE 6 — TESLİM VE RİSK
        6.1. Fiili teslim tarihi: ________________ — tutanak ve anahtar teslimi yapılır.
        6.2. Teslime kadar hasar ve risk satıcıya; teslimden sonra alıcıya aittir (aksi kararlaştırılmadıkça).
        6.3. Taşınmaz boş / dolu teslim: [ ] Boş  [ ] Kiracılı — kira durumu: ________________

        MADDE 7 — VERGİ, HARÇ VE MASRAFLAR
        7.1. Tapu harcı, döner sermaye ve noter / vekâlet masrafları: ________________
             (Yaygın uygulama: taraflarca yarı yarıya; aksi yazılıysa uygulanır.)
        7.2. Emlak vergisi, evsel atık ve birikmiş borçlar teslim tarihine kadar satıcıya; sonrasında alıcıya aittir (mahsup protokolü saklı).
        7.3. Gelir / kurumlar vergisi ve KDV (varsa) yasal yükümlüye aittir.

        MADDE 8 — TEMERRÜT, CAYMA VE CEZAİ ŞART
        8.1. Bedelin süresinde ödenmemesinde satıcı ihtar gönderir; TBK temerrüt hükümleri uygulanır.
        8.2. Tapuya gelmeme / satıştan kaçınma halinde karşı tarafın aynen ifa, dönme ve tazminat hakları saklıdır.
        8.3. Cezai şart (kararlaştırıldıysa): ________________ TL.

        MADDE 9 — ÖZEL ŞARTLAR
        9.1. ________________________________
        9.2. ________________________________

        MADDE 10 — UYUŞMAZLIK VE YETKİ
        10.1. Öncelikle sulh / arabuluculuk.
        10.2. Yetkili mahkeme ve icra daireleri: taşınmazın bulunduğu yer.

        MADDE 11 — YÜRÜRLÜK
        11.1. ____ nüsha düzenlenmiş; taraflarca imzalanmıştır.

        SATICI                                   ALICI
        \(u.fullName)                             ________________
        İmza: ______________                     İmza: ______________
        """
    }

    private func satisVaadi(_ u: DocumentUserInfo) -> String {
        """
        GAYRİMENKUL SATIŞ VAADİ SÖZLEŞMESİ

        Sözleşme Tarihi: \(u.formattedDate)
        Düzenleme Yeri: ________________

        MADDE 1 — TARAFLAR
        1.1. Satışını Vaad Eden (Satıcı): \(u.fullName)
             T.C. / Vergi No: ________________
             Tebligat Adresi: \(u.address)

        1.2. Satın Almayı Vaad Eden (Alıcı): ________________
             T.C. / Vergi No: ________________
             Tebligat Adresi: ________________

        MADDE 2 — TAŞINMAZ
        2.1. Adres: \(u.address)
        2.2. Ada / Parsel / nitelik: \(u.parcelInfo)
        2.3. Bağımsız bölüm (varsa) no / arsa payı: ________________
        2.4. Takyidat beyanı: ________________________________
             [ ] Yoktur  [ ] Vardır — açıklama yukarıda

        MADDE 3 — KONU
        3.1. Satıcı taşınmazın satışını; alıcı belirlenen bedelle satın almayı vaad eder.
        3.2. Kesin satış, tapuda resmî senet ve tescille yapılır. İşbu vaad, tapu öncesi bağlayıcı irade beyanıdır.
        3.3. Noter düzenlemesi / onayı: [ ] Yapılacak  [ ] Yapılmayacak
        3.4. Tapuya şerh: [ ] Şerh edilir  [ ] Şerh edilmez — masraf: ________________

        MADDE 4 — BEDEL VE ÖDEME PLANI
        4.1. Kararlaştırılan satış bedeli: ________________ TL (yazıyla: ________________).
        4.2. Peşinat / kapora: ________________ TL — ödeme tarihi: ________ — IBAN: ________
        4.3. Kalan bedel ödeme planı:
             ________________________________
        4.4. Peşinat satış bedeline mahsup edilir.
        4.5. Geciken ödemelerde temerrüt faizi: yasal faiz / kararlaştırılan oran: ____ %

        MADDE 5 — KESİN SATIŞ SÜRESİ VE KOŞULLARI
        5.1. Tapuda kesin satışın yapılması için son tarih: ____ / ____ / ______
        5.2. Ön koşullar (varsa): ipotek kaldırma, mirasçılık belgesi, imar belgesi, eş muvafakati vb.:
             ________________________________
        5.3. Koşulların gerçekleşmemesinde sorumluluk: [ ] Satıcı  [ ] Alıcı  [ ] Protokol
        5.4. Süre uzatımı yalnız yazılı ek protokolle yapılır.

        MADDE 6 — TARAFLARIN YÜKÜMLÜLÜKLERİ
        6.1. Satıcı; taşınmazı vaad konusu halde muhafaza eder, üçüncü kişiye satamaz / aynı konuda ikinci vaad veremez (şerhli ise).
        6.2. Satıcı tapu günü gerekli belgelerle hazır bulunur; alıcı bedeli ifa eder.
        6.3. Alıcı gerekli finansman / kredi işlemini kendi sorumluluğunda yürütür (kredi koşulu varsa Madde 7).

        MADDE 7 — KREDİ / FİNANSMAN KOŞULU (VARSA)
        7.1. [ ] Satış krediye bağlı değildir.
        7.2. [ ] Alıcının banka kredisi onayı koşuldur. Onay alınamazsa: peşinatın iadesi / protokol: ________________
        7.3. Kredi ekspertiz farkında tarafların hakları: ________________

        MADDE 8 — CEZAİ ŞART VE TEMERRÜT
        8.1. Satıcının kusuruyla satış gerçekleşmezse alıcı; peşinatın iadesini, cezai şartı (____ TL) ve TBK’dan doğan haklarını talep edebilir.
        8.2. Alıcının kusuruyla satış gerçekleşmezse satıcı; peşinatı cezai şart olarak alıkoyabilir / talep edebilir (TBK m. 179 vd., mahkeme indirimi saklı).
        8.3. Aynen ifa talebi kanuni şartlar çerçevesinde saklıdır.

        MADDE 9 — BEYANLAR
        9.1. Satıcı bilinen takyidat ve imar durumunu açıklar: ________________
        9.2. Alıcı incelemeyi yaptığını / yapacağını beyan eder.
        9.3. Ayıp ve zapta karşı tekeffül: kesin satışta TBK / TMK hükümleri uygulanır.

        MADDE 10 — DEVİR
        10.1. Alıcı vaad haklarını satıcının yazılı onayıyla / onay olmadan [ ] devredebilir  [ ] devredemez.

        MADDE 11 — UYUŞMAZLIK VE YETKİ
        11.1. Sulh / arabuluculuk önceliklidir.
        11.2. Yetkili mahkeme: taşınmazın bulunduğu yer mahkemeleri.

        MADDE 12 — YÜRÜRLÜK
        12.1. ____ nüsha imzalanmıştır. Ekler: ödeme planı, tapu fotokopisi, kimlik suretleri.

        SATICI                                   ALICI
        \(u.fullName)                             ________________
        İmza: ______________                     İmza: ______________
        """
    }

    private func taksim(_ u: DocumentUserInfo) -> String {
        """
        TAKSİM / PAYLI MÜLKİYETTE PAYLAŞIM SÖZLEŞMESİ

        Sözleşme Tarihi: \(u.formattedDate)
        Düzenleme Yeri: ________________

        MADDE 1 — PAYDAŞLAR
        1.1. Paydaş 1: \(u.fullName)
             T.C.: ________________ — Pay: ____ / ____ — Adres: \(u.address)
        1.2. Paydaş 2: ________________
             T.C.: ________________ — Pay: ____ / ____ — Adres: ________________
        1.3. Paydaş 3 (varsa): ________________ — Pay: ____ / ____
        1.4. (Diğer paydaşlar EK-A’da.) Tüm paydaşların ehliyeti / temsil belgesi eklenir.

        MADDE 2 — TAŞINMAZ
        2.1. Adres: \(u.address)
        2.2. Ada / Parsel / nitelik / alan: \(u.parcelInfo)
        2.3. Tapu bilgisi: ________________
        2.4. Takyidat: ________________________________

        MADDE 3 — KONU VE AMAÇ
        3.1. Paydaşlar, paylı mülkiyetteki taşınmazı fiilen ve/veya hukuken taksim ederek kullanıma özgülemeyi / aynen bölmeyi / bedel karşılığı tahsisi kabul eder.
        3.2. Hukuki dayanak: TMK paylı mülkiyet hükümleri, İmar ve Kadastro mevzuatı (ifraz gerektiren hallerde).

        MADDE 4 — TAKSİM TÜRLERİ VE ŞEKLİ
        4.1. Taksim türü (işaretleyiniz):
             [ ] Fiili kullanım ayrımı (zilyetlik / kullanım protokolü)
             [ ] Aynen taksim (ifraz / parselasyon)
             [ ] Bedel karşılığı bir paydaşa tahsis (diğerlerine bedel)
             [ ] Bağımsız bölüm / kat tahsisi
        4.2. Kullanım alanları / sınırlar / kroki (EK-B):
             ________________________________
        4.3. Ortak kullanım alanları (yol, avlu, kuyu, bahçe vb.): ________________
        4.4. Fiili taksim, tapudaki pay oranlarını kendiliğinden değiştirmez; sicil değişikliği için ayrı resmî işlem gerekir.

        MADDE 5 — BEDEL VE MAHSUP (VARSA)
        5.1. Bedelli tahsiste ödenecek tutar: ________________ TL
        5.2. Ödeme tarihi / planı: ________________
        5.3. Değer takdir yöntemi: [ ] Anlaşma  [ ] Bilirkişi  [ ] Rayiç / ekspertiz

        MADDE 6 — GİDER, VERGİ VE YÖNETİM
        6.1. Emlak vergisi, aidat, bakım, sigorta ve benzeri giderler:
             [ ] Pay oranına göre  [ ] Fiili kullanıma göre  [ ] Diğer: ________
        6.2. Ortak borçlar ve geçmiş dönem vergileri: ________________
        6.3. Yönetim ve temsil: ________________ paydaşı / ortak karar

        MADDE 7 — İNŞAAT, TADİLAT VE KİRA
        7.1. Esaslı tadilat / yapı için diğer paydaşların yazılı muvafakati gerekir (kanuni istisnalar saklı).
        7.2. Alt kira / üçüncü kişiye kullandırma: [ ] Serbest (kendi alanıyla sınırlı)  [ ] Oybirliği gerekir
        7.3. Gelir paylaşımı (kira vb.): ________________

        MADDE 8 — DEVİR VE ÖNALIM (ŞUFA)
        8.1. Paydaş payını üçüncü kişiye satarken yasal önalım haklarına riayet eder.
        8.2. İşbu sözleşmenin önalım / bildirime ilişkin özel şartı: ________________
        8.3. Devirde yeni paydaş işbu sözleşmeye tabidir: [ ] Evet  [ ] Hayır

        MADDE 9 — SÜRE VE GÖZDEN GEÇİRME
        9.1. Fiili kullanım düzeni süresi: [ ] Belirsiz  [ ] ____ yıl — bitiş: ________
        9.2. Yenileme / değişiklik yazılı protokolle yapılır.

        MADDE 10 — UYUŞMAZLIK
        10.1. Öncelikle sulh; gerekirse arabuluculuk / mahkeme.
        10.2. Yetkili yer: taşınmazın bulunduğu yer mahkemeleri.
        10.3. İzale-i şuyu (paydaşlığın giderilmesi) dava hakkı kanunen saklıdır; taraflar işbu protokolle bunu [ ] sınırlar  [ ] saklı tutar.

        MADDE 11 — YÜRÜRLÜK VE EKLER
        11.1. ____ nüsha imzalanmıştır.
        11.2. Ekler: EK-A paydaş listesi, EK-B kroki / kullanım planı, EK-C tapu örneği.
        11.3. İfraz / tapu tescili ayrı başvuru ve resmi şekil gerektirir.

        PAYDAŞ 1                                 PAYDAŞ 2
        \(u.fullName)                             ________________
        İmza: ______________                     İmza: ______________
        """
    }

    private func feragat(_ u: DocumentUserInfo) -> String {
        """
        HAK FERAGATNAMESİ
        (Taşınmaz / Hukuki İlişki Kaynaklı)

        Tarih: \(u.formattedDate)
        Düzenleme Yeri: ________________

        MADDE 1 — FERAGAT EDEN
        Ad Soyad / Unvan: \(u.fullName)
        T.C. Kimlik No / Vergi No: ________________
        Baba adı / doğum yeri–tarihi (isteğe bağlı): ________________
        Tebligat Adresi: \(u.address)
        Telefon / E-posta: ________________
        Temsilci / vekil (varsa): ________________ — Vekâletname tarihi/no: ________

        MADDE 2 — KARŞI TARAF / İLGİLİ KİŞİ (VARSA)
        Ad Soyad / Unvan: ________________
        Adres: ________________

        MADDE 3 — KONU VE TAŞINMAZ / İLİŞKİ
        3.1. Taşınmaz / parsel: \(u.parcelInfo)
        3.2. Adres / mevki: \(u.address)
        3.3. Hukuki ilişkinin niteliği (işaretleyiniz / açıklayınız):
             [ ] Mülkiyet / pay / zilyetlik iddiası
             [ ] Miras / saklı pay / tenkis talebi
             [ ] Alacak / tazminat / ecrimisil
             [ ] Sözleşme / satış vaadi / kira / kat karşılığı kaynaklı hak
             [ ] Şerh, beyan, önalım, iştira, vefa
             [ ] Diğer: ________________________________

        MADDE 4 — FERAGAT BEYANI
        4.1. Yukarıda tanımlanan konu kapsamındaki hak, alacak, talep, dava ve takip haklarından;
             bilerek, isteyerek, özgür irademle ve hiçbir baskı / tehdit / aldatma altında kalmaksızın
             feragat ettiğimi beyan ve kabul ederim.
        4.2. Feragatın karşılığı:
             [ ] Karşılıksız (ivazsız)
             [ ] Bedelli — Bedel: ________________ TL (yazıyla: ________________)
                 Ödeme tarihi / şekli: ________________ — IBAN: ________________
        4.3. Feragat kapsamı dışındaki açıkça saklı tutulan haklar:
             ________________________________
             [ ] Saklı hak yoktur; feragat kapsamdaki tüm talepleri kapsar.

        MADDE 5 — KAPSAM VE SONUÇLAR
        5.1. Feragat; geçmişe yönelik aynı hukuki sebepten doğan dava, icra, şikâyet ve başvuru haklarını da kapsar (saklı tutulanlar hariç).
        5.2. Feragat eden, aynı konuda yeniden hak ileri sürmeyeceğini; aksi halde karşı tarafın bu feragatnameyi def’i olarak kullanabileceğini kabul eder.
        5.3. Üçüncü kişilerin kanundan doğan hakları (saklı pay vb. kanunen feragat edilemeyenler) saklıdır.
        5.4. Bu feragat, tapu siciline şerh / tescil gerektiriyorsa ilgili işlemler ayrıca yürütülür: [ ] Evet  [ ] Hayır

        MADDE 6 — BEYANLAR
        6.1. Feragat eden fiil ehliyetine sahip olduğunu; belgeyi okuduğunu / kendisine okunduğunu kabul eder.
        6.2. Vekil ile yapılıyorsa vekâlet özel yetki içerir.
        6.3. Yanlış / eksik beyandan feragat eden sorumludur.

        MADDE 7 — UYUŞMAZLIK
        7.1. Yetkili mahkeme: taşınmazın bulunduğu yer / feragat edenin yerleşim yeri mahkemeleri (işaretleyiniz): ________________

        MADDE 8 — YÜRÜRLÜK
        8.1. ____ nüsha düzenlenmiş; imza ile teyit edilmiştir.
        8.2. Noter tasdiki: [ ] Yapılacak  [ ] Yapılmayacak

        FERAGAT EDEN                             (Varsa) KARŞI TARAF / TANIK
        \(u.fullName)                             ________________
        İmza: ____________________               İmza: ____________________

        Tanık 1: ________________ İmza: ________
        Tanık 2: ________________ İmza: ________
        """
    }

    private func kiraSozlesmesi(_ u: DocumentUserInfo) -> String {
        let r = u.rental ?? RentalContractDetails(
            landlordName: u.fullName,
            landlordAddress: u.address,
            propertyDescription: u.parcelInfo
        )

        return """
        KONUT KİRA SÖZLEŞMESİ
        (6098 sayılı Türk Borçlar Kanunu — Konut ve Çatılı İşyeri Kiraları)

        Sözleşme Tarihi: \(u.formattedDate)
        Düzenleme Yeri: ________________
        Sözleşme No (isteğe bağlı): ________________

        MADDE 1 — TARAFLAR
        1.1. Kiraya Veren: \(r.landlordName)
             T.C. / Vergi No: \(r.landlordID.isEmpty ? "________________" : r.landlordID)
             Tebligat Adresi: \(r.landlordAddress)
             Telefon / E-posta: ________________
             (Birden fazla malik varsa ek cetvelde; pay oranları ve temsil belgesi eklenir.)

        1.2. Kiracı: \(r.tenantName)
             T.C. / Vergi No: \(r.tenantID.isEmpty ? "________________" : r.tenantID)
             Tebligat Adresi: \(r.tenantAddress)
             Telefon / E-posta: ________________
             (Birlikte kiracılık varsa tüm kiracılar müteselsil sorumludur.)

        1.3. Kefil (varsa): ________________ — T.C.: ________ — Adres: ________
             Kefalet türü: [ ] Adi  [ ] Müteselsil — Kefalet limiti: ________________ TL

        1.4. Tebligat adresi değişiklikleri 7 gün içinde yazılı / KEP / e-posta ile bildirilir.

        MADDE 2 — KİRALANANIN TANIMI
        2.1. Taşınmaz / bağımsız bölüm: \(r.propertyDescription)
        2.2. Adres: \(u.address)
             (Fiili kullanım adresi farklıysa): ________________
        2.3. Brüt / net m² (beyan): ______ / ______ — Oda sayısı: ____ — Kat: ____
        2.4. Eklentiler: [ ] Kapalı otopark  [ ] Açık park  [ ] Depo  [ ] Bahçe  [ ] Mobilya
             Açıklama: ________________________________
        2.5. Demirbaş ve eşya listesi EK-1’de; teslim tutanağı EK-2’de düzenlenir.
        2.6. Kiralananın durumu teslim tutanağında fotoğraf / video ile belgelenebilir.

        MADDE 3 — KONU VE KULLANIM AMACI
        3.1. Kiraya veren, kiralananı kiracıya kiralar; kiracı \(r.usagePurpose) amacıyla kullanır.
        3.2. Kullanım amacı dışında kullanım, yazılı muvafakat olmadıkça yasaktır.
        3.3. Ticari faaliyet, ofis, depo veya üretim amacı [ ] yasaktır  [ ] sınırlı olarak serbest: ________
        3.4. Konutta kalacak kişiler (ad soyad / yakınlık): ________________
             Misafir süresi makul ölçüyü aşamaz; sürekli üçüncü kişi barındırma yazılı onaya bağlıdır.

        MADDE 4 — SÜRE VE UZAMA
        4.1. Kira başlangıcı: \(r.leaseStart)
        4.2. Kira bitişi: \(r.leaseEnd)
        4.3. Belirli süreli sözleşmede süre sonunda TBK’nın konut kirasına ilişkin uzama ve fesih hükümleri saklıdır.
        4.4. Kiraya verenin süre sonunda tahliye talebi, kanundaki bildirim süreleri ve sebeplerine tabidir.
        4.5. Kiracının bildirimli feshi TBK hükümlerine göre yapılır.

        MADDE 5 — KİRA BEDELİ, ÖDEME VE ARTIŞ
        5.1. Aylık kira bedeli: \(r.monthlyRent) TL (yazıyla: ________________ Türk Lirası).
        5.2. Ödeme günü: her ayın \(r.paymentDay). günü (o günün resmi tatil olması halinde izleyen ilk iş günü).
        5.3. Ödeme yeri / yöntem: banka havalesi–EFT — IBAN: ________________
             Hesap sahibi: ________________ — Açıklama: “Kira — [ay/yıl] — [adres]”
        5.4. Elden ödeme ancak imzalı makbuzla geçerlidir.
        5.5. Kira artışında TBK ve yürürlükteki zorunlu artış sınırları / ilgili mevzuat uygulanır.
             Tarafların artış oranı mutabakatı (mevzuat üst sınırına uygun olmak kaydıyla): ____ %
        5.6. Stopaj / vergi tevkifatı yasal yükümlüye aittir; kiracı stopajı ödemekle yükümlüyse dekont paylaşılır.

        MADDE 6 — GÜVENCE (DEPOZİTO)
        6.1. Güvence bedeli: \(r.deposit) TL (yazıyla: ________________).
        6.2. Güvence, TBK m. 342 çerçevesinde vadeli hesapta nemalandırılır / mevzuata uygun tutulur.
             Hesap / banka bilgisi: ________________
        6.3. Güvence azami sınırı mevzuattaki üst limite tabidir (üç aylık kira bedelini aşamaz — yürürlükteki hükümler).
        6.4. Sözleşme bitiminde; kira, aidat, tüketim, ayıp ve anahtar/eksik demirbaş mahsupları düşüldükten sonra kalan güvence ____ iş günü içinde iade edilir.
        6.5. Uyuşmazlıkta taraflar ihtiyatî mahsup tutanağı düzenleyebilir; kalan yargı / sulh yoluna bırakılır.

        MADDE 7 — GİDERLER VE ABONELİKLER
        7.1. Aidat / ortak gider sorumlusu: \(r.duesResponsibility)
        7.2. Elektrik, su, doğalgaz, internet, telefon abonelik ve tüketim bedelleri aksi yazılı olmadıkça kiracıya aittir.
        7.3. Aboneliklerin kiracı adına geçişi / depozitoları kiracıya aittir; sözleşme bitiminde borçsuz belge sunulur.
        7.4. Emlak vergisi, bina sigortası (zorunlu olanlar hariç yönetim kararları) kiraya verene aittir.
        7.5. Site / apartman yönetim planı ve kat malikleri kurulu kararlarına kiracı uyar; aykırılıktan doğan cezalar kusura göre sorumluya aittir.
        7.6. Birikmiş aidat / borçlar teslim anında tutanakla belirlenir; kime ait olduğu yazılır.

        MADDE 8 — TESLİM VE ANAHTAR
        8.1. Teslim tarihi: \(r.leaseStart) (farklıysa: ________)
        8.2. Anahtar adedi: ____ takım — yedek anahtar / kart / kumanda: ____
        8.3. Kiracı anahtarı çoğaltamaz, kapı kilidini kiraya verenin onayı olmadan değiştiremez (acil güvenlik hariç; derhal bildirilir).
        8.4. Teslimde mevcut ayıplar EK-2 tutanağa yazılır; yazılmayan görünür ayıplardan kiracı sorumlu tutulamaz (TBK).

        MADDE 9 — KULLANIM, BAKIM VE ONARIM
        9.1. Kiracı kiralananı özenle, tahsis amacına ve komşuluk hukukuna uygun kullanır.
        9.2. Küçük temizlik ve bakım (ampul, musluk contası, filitre vb. olağan giderler) kiracıya; esaslı onarım ve yapısal kusurlar kiraya verene aittir (TBK ve yargılama/ uygulamaya uygun ayrım).
        9.3. Acil onarım ihtiyacını kiracı derhal bildirir; kiraya veren makul sürede giderir.
        9.4. Kiraya verenin kusuruyla kullanılamaz hale gelmede kiracının kira indirimi / ayıptan doğan hakları saklıdır.
        9.5. Evcil hayvan: [ ] Yasak  [ ] Serbest — şartlar: ________ (zarar kiracıya aittir).
        9.6. Sigara: [ ] Serbest  [ ] Kapalı alanda yasak — zarar ve koku giderme kiracıya aittir.

        MADDE 10 — TADİLAT, ALT KİRA VE DEVİR
        10.1. Esaslı tadilat, duvar delme, tesisat değişimi yalnızca kiraya verenin yazılı onayıyla yapılır.
        10.2. Onaysız tadilat eski hale getirme ve tazminat yükümlülüğü doğurur.
        10.3. Alt kira, kullanımın bırakılması veya sözleşmenin devri yalnız yazılı muvafakatle mümkündür (TBK).
        10.4. Onaylı tadilatlarda sözleşme bitiminde: [ ] Eski hale getirme  [ ] Olduğu gibi bırakma (bedelsiz / bedelli): ________

        MADDE 11 — SİGORTA VE RİSK
        11.1. Zorunlu deprem sigortası (DASK) kiraya verene / yasal yükümlüye aittir; poliçe örneği taleple verilir.
        11.2. Eşya / sorumluluk sigortası kiracıya önerilir; yaptırılmazsa risk kiracıya aittir.
        11.3. Yangın, su baskını, hırsızlık vb. hallerde taraflar birbirini derhal bilgilendirir.

        MADDE 12 — GİRİŞ HAKKI VE GÖSTERME
        12.1. Kiraya veren / temsilcisi, zorunlu onarım veya satış-kira gösterme amacıyla uygun saatte, makul süre önce haber vererek girebilir (acil hâller hariç).
        12.2. Satış / yeniden kiralama göstermelerinde kiracı makul ölçüde izin verir.

        MADDE 13 — TEMERRÜT VE CEZAİ ŞART
        13.1. Kira bedeli süresinde ödenmezse kiraya veren ihtar keşide eder; TBK ve İcra İflas Kanunu hükümleri saklıdır.
        13.2. Temerrüt faizi: yasal faiz / kararlaştırılan oran: ____ % (kanuni sınırlar saklı).
        13.3. İki haklı ihtara rağmen ödememe vb. yasal tahliye sebepleri saklıdır.
        13.4. Cezai şart kararlaştırıldıysa: ________________ TL — mahkeme indirimi (TBK m. 182) saklıdır.
        13.5. Aşırı / kanuna aykırı cezai şart hükümleri yazılsa dahi emredici hükümlere aykırı olanlar uygulanmaz.

        MADDE 14 — FESİH, TAHLİYE VE TAHLİYE TAAHHÜDÜ
        14.1. Bildirimli fesih, önemli sebeple fesih, gereksinim, yeniden inşa/imar ve diğer tahliye sebepleri TBK konut kirası hükümlerine tabidir.
        14.2. Tahliye taahhüdü: [ ] Yok  [ ] Var — taahhüt tarihi: ________ — tahliye tarihi: ________ (EK-3).
             Tahliye taahhüdünün geçerliliği yasal şekil şartlarına bağlıdır.
        14.3. Tahliyede kiralanan temiz, demirbaş listesine uygun ve borçsuz teslim edilir; anahtarlar iade edilir.
        14.4. Geç tahliyede: [ ] günlük ____ TL kullanım bedeli / ecrimisil talebi saklı  [ ] ayrıca protokol

        MADDE 15 — KİŞİSEL VERİLER VE GİZLİLİK
        15.1. Taraflar kimlik ve iletişim verilerini yalnızca sözleşme ifası ve yasal zorunluluklarla işler (KVKK).
        15.2. Sözleşme metni ve ekleri üçüncü kişilere gereksiz yere açıklanmaz.

        MADDE 16 — ÖZEL ŞARTLAR
        16.1. ________________________________
        16.2. ________________________________
        16.3. İşbu özel şartlar emredici mevzuata aykırı olamaz.

        MADDE 17 — UYUŞMAZLIK VE YETKİ
        17.1. Öncelikle sulh; kanunen zorunluysa arabuluculuk.
        17.2. Yetkili mahkeme ve icra daireleri: taşınmazın bulunduğu yer / davalının yerleşim yeri (HMK’ya uygun).

        MADDE 18 — YÜRÜRLÜK VE EKLER
        18.1. İşbu sözleşme ____ madde ve ____ nüsha olarak düzenlenmiş; taraflarca okunmuş / okutulmuş ve imzalanmıştır.
        18.2. Ekler: EK-1 Demirbaş listesi, EK-2 Teslim tutanağı (fotoğraflar), EK-3 Tahliye taahhüdü (varsa), EK-4 Kimlik suretleri, EK-5 Yönetim planı özeti (varsa).
        18.3. Elle yapılan ekler / değişiklikler her iki tarafça paraflanmadıkça geçersizdir.

        KİRAYA VEREN                             KİRACI
        \(r.landlordName)                         \(r.tenantName)
        İmza: ______________                     İmza: ______________
        Tarih: ____________                      Tarih: ____________

        (Varsa) KEFİL
        Ad Soyad: ________________  İmza: ______________
        """
    }


    // MARK: - Ortak dilekçe iskeleti

    private func petition(userInfo: DocumentUserInfo, subject: String, body: String) -> String {
        """
        \(type.recipient)

        Tarih: \(userInfo.formattedDate)

        Konu: \(subject)

        Sayın Yetkili,

        Başvuru Sahibi
        Ad Soyad / Unvan: \(userInfo.fullName)
        Tebligat Adresi: \(userInfo.address)
        Taşınmaz / Parsel Bilgisi: \(userInfo.parcelInfo)

        \(body)

        Gereğini bilgilerinize arz ederim.

        Saygılarımla,

        Ad Soyad: \(userInfo.fullName)
        İmza: ____________________
        Ekler (varsa): Kimlik fotokopisi, tapu örneği, vekâletname, diğer: ________
        """
    }
}
