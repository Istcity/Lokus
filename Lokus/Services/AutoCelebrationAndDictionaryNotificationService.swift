// MIT License
// Copyright (c) 2025 Sinan Nergiz — Lokus
//
// Türkiye Resmi/Dini Bayram Kutlamaları (2026-2030, 5 Yıllık Takvim) ve
// Haftada 2 Gün (Salı & Cuma, Sabah 10:00) Özgün Tapu Sözlüğü Yerel Bildirim Servisi.

import Foundation
import UserNotifications

@MainActor
final class AutoCelebrationAndDictionaryNotificationService {
    static let shared = AutoCelebrationAndDictionaryNotificationService()

    private init() {}

    // MARK: - Bildirim İzni ve Senkronizasyon

    func syncNotifications() async {
        let center = UNUserNotificationCenter.current()
        let settings = await center.notificationSettings()

        if settings.authorizationStatus == .notDetermined {
            _ = try? await center.requestAuthorization(options: [.alert, .sound, .badge])
        }

        await rescheduleAllNotifications()
    }

    func rescheduleAllNotifications() async {
        let center = UNUserNotificationCenter.current()
        let settings = await center.notificationSettings()
        guard settings.authorizationStatus == .authorized || settings.authorizationStatus == .provisional else { return }

        // Önceki Lokus otomatik bildirimlerini temizle
        let pending = await center.pendingNotificationRequests()
        let idsToRemove = pending.map(\.identifier).filter {
            $0.starts(with: "lokus_holiday_") || $0.starts(with: "lokus_dict_")
        }
        center.removePendingNotificationRequests(withIdentifiers: idsToRemove)

        // Daimi Otomatik Zamanlama
        scheduleFiveYearHolidays(center: center)
        scheduleTapuDictionaryWeeklyNotifications(center: center)
    }

    // MARK: - 1. Türkiye 5 Yıllık Resmi ve Dini Bayramlar Takvimi (Sabah 10:00)

    private struct HolidayEvent {
        let id: String
        let year: Int
        let month: Int
        let day: Int
        let title: String
        let body: String
    }

    private static let maxHolidayNotifications = 24
    private static let maxDictionaryWeeks = 12 // 12 hafta × 2 gün = 24 bildirim (toplam ≤48, iOS 64 sınırının altında)

    private func scheduleFiveYearHolidays(center: UNUserNotificationCenter) {
        let events = generateFiveYearHolidayCalendar()
        let now = Date()
        let cal = Calendar.current

        let upcoming: [(event: HolidayEvent, comps: DateComponents, date: Date)] = events.compactMap { event in
            var comps = DateComponents()
            comps.year = event.year
            comps.month = event.month
            comps.day = event.day
            comps.hour = 10 // Sabah tam 10:00
            comps.minute = 0
            comps.timeZone = .current
            guard let eventDate = cal.date(from: comps), eventDate > now else { return nil }
            return (event, comps, eventDate)
        }
        .sorted { $0.date < $1.date }
        .prefix(Self.maxHolidayNotifications)
        .map { $0 }

        for item in upcoming {
            let event = item.event
            let content = UNMutableNotificationContent()
            content.title = event.title
            content.body = event.body
            content.sound = .default
            content.userInfo = ["type": "celebration", "id": event.id, "year": event.year]

            let trigger = UNCalendarNotificationTrigger(dateMatching: item.comps, repeats: false)
            let request = UNNotificationRequest(
                identifier: "lokus_holiday_\(event.id)_\(event.year)",
                content: content,
                trigger: trigger
            )
            center.add(request)
        }
    }

    /// 2026 - 2030 (5 Yıl) Türkiye Takvimi ve Özgün Mesajlar
    private func generateFiveYearHolidayCalendar() -> [HolidayEvent] {
        var list: [HolidayEvent] = []

        // Yıllara Göre Özgün Yılbaşı Mesajları
        let newYearWishes: [Int: (title: String, body: String)] = [
            2026: ("🎉 Mutlu Yıllar 2026!", "Lokus ailesi olarak yeni yılınızı kutlar; 2026'da hayallerinizdeki yuvaya ve doğru gayrimenkul yatırımlarına ulaşmanızı dileriz."),
            2027: ("✨ 2027 Yılınız Kutlu Olsun!", "Yeni yılın ailenize sağlık, mutluluk ve değer kazanan huzurlu yatırımlar getirmesini temenni ederiz."),
            2028: ("🌟 Hoş Geldin 2028!", "2028 yılında da sağlam adımlar ve doğru konum analizleriyle Lokus her zaman yanınızda. Mutlu yıllar!"),
            2029: ("🎯 2029 Yılında Yeni Başarılar!", "Yeni yılın hanenize bereket, geleceğinize güven ve en doğru gayrimenkul fırsatlarını getirmesini dileriz."),
            2030: ("🚀 2030 Yılı Kutlu Olsun!", "2030'a girerken geleceğe sağlam temellerle adım atın; sağlık ve başarı dolu bir yıl dileriz.")
        ]

        for year in 2026...2030 {
            // 1. Yılbaşı (1 Ocak)
            if let wish = newYearWishes[year] {
                list.append(HolidayEvent(id: "new_year", year: year, month: 1, day: 1, title: wish.title, body: wish.body))
            }

            // 2. 23 Nisan Ulusal Egemenlik ve Çocuk Bayramı
            list.append(HolidayEvent(
                id: "cocuk_bayrami",
                year: year,
                month: 4,
                day: 23,
                title: "🇹🇷 23 Nisan Ulusal Egemenlik ve Çocuk Bayramı",
                body: "Gazi Mustafa Kemal Atatürk'ün tüm dünya çocuklarına armağan ettiği 23 Nisan Ulusal Egemenlik ve Çocuk Bayramımız kutlu olsun!"
            ))

            // 3. 1 Mayıs Emek ve Dayanışma Günü
            list.append(HolidayEvent(
                id: "emek_gunu",
                year: year,
                month: 5,
                day: 1,
                title: "⚒️ 1 Mayıs Emek ve Dayanışma Günü",
                body: "Ülkemizin büyümesinde ve geleceğin inşasında alın teri döken tüm emekçilerimizin 1 Mayıs Emek ve Dayanışma Günü kutlu olsun."
            ))

            // 4. 19 Mayıs Atatürk'ü Anma, Gençlik ve Spor Bayramı
            list.append(HolidayEvent(
                id: "genclik_bayrami",
                year: year,
                month: 5,
                day: 19,
                title: "🇹🇷 19 Mayıs Gençlik ve Spor Bayramı",
                body: "Milli mücadele meşalesinin Samsun'da yakıldığı bu tarihi günde, 19 Mayıs Atatürk'ü Anma, Gençlik ve Spor Bayramımız kutlu olsun!"
            ))

            // 5. 15 Temmuz Demokrasi ve Milli Birlik Günü
            list.append(HolidayEvent(
                id: "demokrasi_gunu",
                year: year,
                month: 7,
                day: 15,
                title: "🇹🇷 15 Temmuz Demokrasi ve Milli Birlik Günü",
                body: "Milletimizin birlik ve beraberlik destanı yazdığı 15 Temmuz'da vatanımız uğruna can veren tüm şehitlerimizi rahmet ve minnetle anıyoruz."
            ))

            // 6. 30 Ağustos Zafer Bayramı
            list.append(HolidayEvent(
                id: "zafer_bayrami",
                year: year,
                month: 8,
                day: 30,
                title: "🇹🇷 30 Ağustos Zafer Bayramımız Kutlu Olsun!",
                body: "Büyük Taarruz ve Başkomutanlık Meydan Muharebesi zaferinin yıl dönümünde tüm kahramanlarımızı saygı, rahmet ve minnetle anıyoruz."
            ))

            // 7. 29 Ekim Cumhuriyet Bayramı (Cumhuriyet Yılı Hesaplamalı)
            let republicYear = year - 1923
            list.append(HolidayEvent(
                id: "cumhuriyet_bayrami",
                year: year,
                month: 10,
                day: 29,
                title: "🇹🇷 29 Ekim Cumhuriyet Bayramı",
                body: "Cumhuriyetimizin \(republicYear). kuruluş yıl dönümü kutlu olsun! Başta Gazi Mustafa Kemal Atatürk olmak üzere istiklal kahramanlarımızı saygıyla anıyoruz. Yaşasın Cumhuriyet!"
            ))

            // 8. 18 Mart Çanakkale Zaferi ve Şehitleri Anma Günü
            list.append(HolidayEvent(
                id: "canakkale_zaferi",
                year: year,
                month: 3,
                day: 18,
                title: "🇹🇷 18 Mart Çanakkale Zaferi",
                body: "Çanakkale Zaferi'nin yıl dönümünde Gazi Mustafa Kemal Atatürk ve vatanımız uğruna can veren tüm kahramanlarımızı saygı, rahmet ve minnetle anıyoruz."
            ))

            // 9. 10 Kasım Atatürk'ü Anma Günü
            list.append(HolidayEvent(
                id: "ataturk_anma",
                year: year,
                month: 11,
                day: 10,
                title: "🇹🇷 10 Kasım Atatürk'ü Anma Günü",
                body: "Cumhuriyetimizin kurucusu Gazi Mustafa Kemal Atatürk'ü ebediyete intikalinin yıl dönümünde derin saygı, rahmet ve minnetle anıyoruz."
            ))
        }

        // Dini Bayramlar (2026 - 2030 Diyanet Astronomik Takvim Verileri)
        let religiousHolidays: [(id: String, y: Int, m: Int, d: Int, title: String, body: String)] = [
            // 2026
            ("kadir_gecesi", 2026, 3, 15, "✨ Kadir Gecemiz Mübarek Olsun", "Bin aydan daha hayırlı olan mübarek Kadir Gecesi'nin hanenize huzur, sağlık ve sonsuz bereket getirmesini dileriz."),
            ("ramazan_bayrami", 2026, 3, 20, "🍬 Ramazan Bayramınız Kutlu Olsun", "Sevdiklerinizle bir arada, neşe, huzur ve sağlık dolu güzel bir bayram geçirmeniz dileğiyle."),
            ("kurban_bayrami", 2026, 5, 27, "🐑 Kurban Bayramınız Mübarek Olsun", "Paylaşmanın ve dayanışmanın bereketiyle dolu, sevdiklerinizle huzurlu bir Kurban Bayramı dileriz."),

            // 2027
            ("kadir_gecesi", 2027, 3, 5, "✨ Kadir Gecemiz Mübarek Olsun", "Duaların kabul olduğu bu mübarek gecede hanenizden huzur, kalbinizden sevgi eksik olmasın."),
            ("ramazan_bayrami", 2027, 3, 10, "🍬 Ramazan Bayramınız Mübarek Olsun", "Bayram coşkusunun hanenizi şenlendirdiği, sağlık ve mutluluk dolu nice bayramlar dileriz."),
            ("kurban_bayrami", 2027, 5, 16, "🐑 Kurban Bayramınız Mübarek Olsun", "Kurban Bayramı'nın ailenize esenlik, sofralarınıza bereket ve kalplerinize huzur getirmesini temenni ederiz."),

            // 2028
            ("kadir_gecesi", 2028, 2, 22, "✨ Kadir Gecemiz Mübarek Olsun", "Bu kutlu gecenin ülkemize ve tüm hanelere barış, şifa ve esenlik getirmesini dileriz."),
            ("ramazan_bayrami", 2028, 2, 27, "🍬 Ramazan Bayramınız Kutlu Olsun", "Gönüllerin birleştiği, sevgi ve kardeşlik dolu mutlu bir Ramazan Bayramı geçirmenizi dileriz."),
            ("kurban_bayrami", 2028, 5, 5, "🐑 Kurban Bayramınız Mübarek Olsun", "Kurban Bayramı'nın getirdiği manevi huzur ve bereketin tüm yıl boyunca sizinle olması dileğiyle."),

            // 2029
            ("kadir_gecesi", 2029, 2, 10, "✨ Kadir Gecemiz Mübarek Olsun", "Kadir Gecesi'nin aydınlığı tüm hanelerimize dolsun; dualarınızın kabul olduğu hayırlı bir gece dileriz."),
            ("ramazan_bayrami", 2029, 2, 15, "🍬 Ramazan Bayramınız Kutlu Olsun", "Sevgi, hoşgörü ve dayanışma duygularının çoğaldığı huzur dolu bir bayram dileriz."),
            ("kurban_bayrami", 2029, 4, 24, "🐑 Kurban Bayramınız Mübarek Olsun", "Birlik ve beraberliğimizin pekiştiği, bereketli ve neşeli bir bayram geçirmenizi temenni ederiz."),

            // 2030
            ("kadir_gecesi", 2030, 1, 31, "✨ Kadir Gecemiz Mübarek Olsun", "Mübarek Kadir Gecesi'nin ailenize sağlık, afiyet ve huzur getirmesini dileriz."),
            ("ramazan_bayrami", 2030, 2, 5, "🍬 Ramazan Bayramınız Kutlu Olsun", "Sağlıkla sevdiklerinizle kucaklaştığınız, neşeyle dolu harika bir Ramazan Bayramı dileriz."),
            ("kurban_bayrami", 2030, 4, 14, "🐑 Kurban Bayramınız Mübarek Olsun", "Hanenizin bereketle dolup taştığı, esenlik dolu mutlu bir Kurban Bayramı dileriz.")
        ]

        for item in religiousHolidays {
            list.append(HolidayEvent(id: item.id, year: item.y, month: item.m, day: item.d, title: item.title, body: item.body))
        }

        return list
    }

    // MARK: - 2. Haftada 2 Gün "Tapu & Gayrimenkul Sözlüğü" (Salı & Cuma — Sabah 10:00 Döngüsü)

    private struct TapuDictionaryMessage {
        let term: String
        let tuesdayHeader: String
        let tuesdayBody: String
        let fridayHeader: String
        let fridayBody: String
    }

    private let dictionaryBank: [TapuDictionaryMessage] = [
        TapuDictionaryMessage(
            term: "İntifa Hakkı",
            tuesdayHeader: "📖 Haftanın Tapu Terimi: İntifa Hakkı",
            tuesdayBody: "İntifa hakkı, bir taşınmazdan tam yararlanma ve oturma/kullanma yetkisi verir. Verimli ve başarılı bir hafta dileriz!",
            fridayHeader: "🏡 İyi Hafta Sonları & Tapu Bilgisi: İntifa Hakkı",
            fridayBody: "İntifa hakkı bulunan bir mülk satılsa dahi hak sahibinin oturma hakkı tapuda devam eder. Keyifli bir hafta sonu dileriz!"
        ),
        TapuDictionaryMessage(
            term: "Şufa (Önalım) Hakkı",
            tuesdayHeader: "📖 Haftanın Tapu Terimi: Şufa Hakkı",
            tuesdayBody: "Hisseli taşınmazlarda bir ortak payını satarken diğer hissedarların öncelikle satın alma hakkıdır. İyi haftalar!",
            fridayHeader: "🏡 İyi Hafta Sonları & Tapu Bilgisi: Şufa Hakkı",
            fridayBody: "Hisseli tapu alırken noterden feragatname alınmazsa diğer ortaklar satışı dava yoluyla geri alabilir. Huzurlu bir hafta sonu dileriz!"
        ),
        TapuDictionaryMessage(
            term: "Kat İrtifakı vs Kat Mülkiyeti",
            tuesdayHeader: "📖 Haftanın Tapu Terimi: Kat Mülkiyeti Farkı",
            tuesdayBody: "Kat irtifakı inşaat halindeki payı, Kat Mülkiyeti ise iskanı alınmış kesin bağımsız bölümü ifade eder. Başarılı bir hafta dileriz!",
            fridayHeader: "🏡 İyi Hafta Sonları & Tapu Bilgisi: İskan Güvencesi",
            fridayBody: "Kat Mülkiyetli dairelerde yapı kullanım izin belgesi (iskan) tamdır; abonelikler ve krediler sorunsuz işler. Mutlu hafta sonları!"
        ),
        TapuDictionaryMessage(
            term: "Gabari ve Emsal (KAKS)",
            tuesdayHeader: "📖 Haftanın Tapu Terimi: Gabari & Emsal",
            tuesdayBody: "Gabari binanın azami yüksekliğini, Emsal (KAKS) ise arsa üzerine yapılabilecek toplam net kapalı alanı belirler. İyi haftalar!",
            fridayHeader: "🏡 İyi Hafta Sonları & Tapu Bilgisi: İmar Katsayıları",
            fridayBody: "Arsa yatırımı yaparken TAKS ve KAKS oranları inşaat getirisini doğrudan belirleyen en kritik katsayılardır. Keyifli hafta sonları!"
        ),
        TapuDictionaryMessage(
            term: "İpotek Terkini",
            tuesdayHeader: "📖 Haftanın Tapu Terimi: İpotek Terkini",
            tuesdayBody: "Konut kredisi kapandıktan sonra banka yazısıyla tapu kütüğündeki ipotek kaydının silinmesi işlemidir. Kolaylıklar dileriz!",
            fridayHeader: "🏡 İyi Hafta Sonları & Tapu Bilgisi: Temiz Tapu",
            fridayBody: "Ev satışı öncesinde ipotek terkini harcının yatırılıp tapunun temiz hale getirilmesi alıcıya tam güven verir. İyi hafta sonları!"
        ),
        TapuDictionaryMessage(
            term: "Cins Tashihi",
            tuesdayHeader: "📖 Haftanın Tapu Terimi: Cins Tashihi",
            tuesdayBody: "Tapudaki vasfın (örneğin 'Tarla' iken üzerine bina yapılarak 'Evli Bahçe'ye) güncellenmesi işlemidir. İyi bir hafta dileriz!",
            fridayHeader: "🏡 İyi Hafta Sonları & Tapu Bilgisi: Tapuda Doğru Vasıf",
            fridayBody: "Cins tashihi yapılmamış yapılar resmi kayıtlarda arsa görünebilir; tashihi tamamlanmış tapular değerini korur. Mutlu hafta sonları!"
        ),
        TapuDictionaryMessage(
            term: "İzale-i Şüyu (Ortaklığın Giderilmesi)",
            tuesdayHeader: "📖 Haftanın Tapu Terimi: İzale-i Şüyu",
            tuesdayBody: "Miras veya hisseli mülklerde anlaşamayan ortakların mülkü mahkeme yoluyla açık artırmada satıp paylaştırması davasıdır.",
            fridayHeader: "🏡 İyi Hafta Sonları & Tapu Bilgisi: Hisseli Mülk Çözümü",
            fridayBody: "Hissedarlar kendi aralarında rızai taksim yaparsa uzun mahkeme süreçlerine gerek kalmaz. Huzur dolu bir hafta sonu dileriz!"
        ),
        TapuDictionaryMessage(
            term: "Tevhit ve İfraz",
            tuesdayHeader: "📖 Haftanın Tapu Terimi: Tevhit & İfraz",
            tuesdayBody: "İfraz büyük bir parselin bölünmesi, Tevhit ise komşu parsellerin tek bir ada/parsel tapusunda birleştirilmesidir. İyi haftalar!",
            fridayHeader: "🏡 İyi Hafta Sonları & Tapu Bilgisi: Parsel Optimizasyonu",
            fridayBody: "Doğru ifraz ve tevhit uygulamaları arsa üzerinde daha geniş ve düzenli inşaat imkanı sağlar. Keyifli hafta sonları!"
        ),
        TapuDictionaryMessage(
            term: "Rayiç Bedel & Gerçek Değer",
            tuesdayHeader: "📖 Haftanın Tapu Terimi: Rayiç Bedel",
            tuesdayBody: "Belediyelerce belirlenen asgari vergi değeridir; tapu harçları bu tutarın altında beyan edilemez. Başarılı bir hafta dileriz!",
            fridayHeader: "🏡 İyi Hafta Sonları & Tapu Bilgisi: Değerleme Esasları",
            fridayBody: "Piyasa değeri ile belediye rayici farklıdır; tapu satışında gerçek alım-satım değerini beyan etmek cezai riskleri önler. Mutlu hafta sonları!"
        ),
        TapuDictionaryMessage(
            term: "Hisseli Tapuda Rızai Taksim",
            tuesdayHeader: "📖 Haftanın Tapu Terimi: Rızai Taksim",
            tuesdayBody: "Hisseli arazilerde tüm ortakların noterde imzaladığı kullanım paylaşım sözleşmesidir. Huzurlu ve verimli bir hafta dileriz!",
            fridayHeader: "🏡 İyi Hafta Sonları & Tapu Bilgisi: Fiili Taksim Güvencesi",
            fridayBody: "Rızai taksim krokisi bulunan hisseli parsellerde her ortağın kullanacağı yer sınırlandırılmış olur, ihtilafları önler. İyi hafta sonları!"
        ),
        TapuDictionaryMessage(
            term: "Tarımsal Sit & Koruma Havzası",
            tuesdayHeader: "📖 Haftanın Tapu Terimi: Tarımsal Sit Alanı",
            tuesdayBody: "Büyük ova koruma alanlarında kalan parsellerde yapılaşma ve ifraz katı tarım kanunlarına tabidir. İyi haftalar dileriz!",
            fridayHeader: "🏡 İyi Hafta Sonları & Tapu Bilgisi: Tarım Arazisi İpuçları",
            fridayBody: "Tarla alırken il/ilçe tarım müdürlüğü izinlerini kontrol etmek, imar dışı arazi yatırımlarında mağduriyeti engeller. Mutlu hafta sonları!"
        ),
        TapuDictionaryMessage(
            term: "Tapu Şerhleri ve Beyanlar",
            tuesdayHeader: "📖 Haftanın Tapu Terimi: Tapu Şerhi Nedir?",
            tuesdayBody: "Mülkiyet hakkını kısıtlayan haciz, ipotek, intifa veya aile konutu gibi kayıtların tapu kütüğüne işlenmesidir. Kolaylıklar dileriz!",
            fridayHeader: "🏡 İyi Hafta Sonları & Tapu Bilgisi: Temiz Kütük Kontrolü",
            fridayBody: "Satın alma öncesinde Tapu ve Kadastro WebTapu üzerinden takyidat belgesi incelemek en temel güvenlik adımıdır. İyi hafta sonları!"
        ),
        TapuDictionaryMessage(
            term: "Ecrimisil (Haksız İşgal)",
            tuesdayHeader: "📖 Haftanın Tapu Terimi: Ecrimisil",
            tuesdayBody: "Bir taşınmazı hak sahibinin rızası olmaksızın kullanan kişiden geriye dönük talep edilen haksız işgal tazminatıdır. Başarılı haftalar!",
            fridayHeader: "🏡 İyi Hafta Sonları & Tapu Bilgisi: İşgal Tazminatı",
            fridayBody: "Hisseli mülklerde bir paydaş diğer paydaşların kullanımını engellerse ecrimisil talep edilebilir. Huzur dolu bir hafta sonu dileriz!"
        ),
        TapuDictionaryMessage(
            term: "Yapı Kayıt Belgesi & İmar Barışı",
            tuesdayHeader: "📖 Haftanın Tapu Terimi: Yapı Kayıt Belgesi",
            tuesdayBody: "Ruhsatsız binalar için geçici kullanım izni sağlayan belgedir; kalıcı kat mülkiyeti için cins tashihi şarttır. İyi haftalar!",
            fridayHeader: "🏡 İyi Hafta Sonları & Tapu Bilgisi: Yapı Kayıt Denetimi",
            fridayBody: "Yapı kayıt belgesinin iptal edilip edilmediğini belediye ve Çevre Şehircilik kayıtlarından sorgulamak kritiktir. Keyifli hafta sonları!"
        ),
        TapuDictionaryMessage(
            term: "Yola Terk ve Düzenleme Ortaklık Payı (DOP)",
            tuesdayHeader: "📖 Haftanın Tapu Terimi: Yola Terk & DOP",
            tuesdayBody: "İmar uygulaması sırasında kamuya yol, park ve okul alanı için parselden yapılan yasal kesintidir. Başarılı bir hafta dileriz!",
            fridayHeader: "🏡 İyi Hafta Sonları & Tapu Bilgisi: Net Parsel Alanı",
            fridayBody: "Ham parsel satın alırken imar planındaki terk oranları net inşaat alanınızı belirler. Mutlu bir hafta sonu dileriz!"
        ),
        TapuDictionaryMessage(
            term: "Enerji Kimlik Belgesi (EKB)",
            tuesdayHeader: "📖 Haftanın Tapu Terimi: Enerji Kimlik Belgesi",
            tuesdayBody: "Binaların enerji tüketimi ve yalıtım sınıfını (A-G) belgeleyen resmi rapordur; satış ve kiralamada zorunludur. İyi haftalar!",
            fridayHeader: "🏡 İyi Hafta Sonları & Tapu Bilgisi: Düşük Fatura Konforu",
            fridayBody: "Yüksek EKB sınıfına sahip konutlar kışın ısıtma, yazın soğutma giderlerinde %40'a varan tasarruf sağlar. Huzurlu hafta sonları!"
        ),
        TapuDictionaryMessage(
            term: "Tapu Güvenli Ödeme Sistemi",
            tuesdayHeader: "📖 Haftanın Tapu Terimi: Güvenli Ödeme",
            tuesdayBody: "Tapu devri ile satış bedelinin banka emanet hesabında eşzamanlı takasını sağlayan güvenli sistemdir. Kolaylıklar dileriz!",
            fridayHeader: "🏡 İyi Hafta Sonları & Tapu Bilgisi: Sıfır Riskli Devir",
            fridayBody: "Nakit taşıma riskini ve sahteciliği tamamen ortadan kaldıran Tapu Takas/Güvenli Ödeme sistemi tüm bankalarda aktiftir. İyi hafta sonları!"
        ),
        TapuDictionaryMessage(
            term: "Kira Çarpanı ve Amortisman Süresi",
            tuesdayHeader: "📖 Haftanın Tapu Terimi: Amortisman Süresi",
            tuesdayBody: "Bir mülkün satın alma bedelinin kaç yılda biriken kira getirisiyle amorti edileceğini gösteren yatırım metriğidir. İyi haftalar!",
            fridayHeader: "🏡 İyi Hafta Sonları & Tapu Bilgisi: Doğru Kira Getirisi",
            fridayBody: "Türkiye ortalamasında 15-18 yıl arası kira amortismanı başarılı bir konut yatırımı göstergesidir. Keyifli hafta sonları!"
        ),
        TapuDictionaryMessage(
            term: "Aplikasyon & Sınır Tespiti",
            tuesdayHeader: "📖 Haftanın Tapu Terimi: Aplikasyon Krokisi",
            tuesdayBody: "Tapu kütüğündeki tescilli parsel sınırlarının LİHKAB mühendislerince araziye kazıklarla çakılması işlemidir. İyi haftalar!",
            fridayHeader: "🏡 İyi Hafta Sonları & Tapu Bilgisi: Doğru Yeri Satın Alın",
            fridayBody: "Arsa veya tarla alırken gösterilen yer ile tapudaki koordinatların uyumu aplikasyonla kesinleşir. Güvenli hafta sonları dileriz!"
        ),
        TapuDictionaryMessage(
            term: "Geçit Hakkı (İrtifak)",
            tuesdayHeader: "📖 Haftanın Tapu Terimi: Geçit Hakkı",
            tuesdayBody: "Genel yola çıkışı bulunmayan bir taşınmaz malikinin komşu parsel üzerinden yol hakkı talep etmesidir. Başarılı bir hafta dileriz!",
            fridayHeader: "🏡 İyi Hafta Sonları & Tapu Bilgisi: Yolu Olmayan Araziler",
            fridayBody: "Yola cephesi olmayan parsellerde geçit hakkı tapu kütüğüne tescil edilmeden inşaat ruhsatı alınamaz. Huzurlu hafta sonları!"
        )
    ]

    private func scheduleTapuDictionaryWeeklyNotifications(center: UNUserNotificationCenter) {
        // Eski statik tekrarlayan bildirimleri temizle
        center.removePendingNotificationRequests(withIdentifiers: ["lokus_dict_tuesday", "lokus_dict_friday"])

        let calendar = Calendar.current
        let now = Date()

        // Önümüzdeki 12 hafta (24 bildirim) için kayan pencereli Salı ve Cuma döngüsü
        for weekOffset in 0..<Self.maxDictionaryWeeks {
            guard let targetWeekDate = calendar.date(byAdding: .weekOfYear, value: weekOffset, to: now) else { continue }
            let weekNumber = calendar.component(.weekOfYear, from: targetWeekDate)
            let item = dictionaryBank[abs(weekNumber) % dictionaryBank.count]

            // Salı Günü Sabah 10:00 (Weekday: 3, Hour: 10, Minute: 0)
            var tuesdayComps = calendar.dateComponents([.yearForWeekOfYear, .weekOfYear], from: targetWeekDate)
            tuesdayComps.weekday = 3
            tuesdayComps.hour = 10
            tuesdayComps.minute = 0

            if let tuesdayDate = calendar.date(from: tuesdayComps), tuesdayDate > now {
                let tuesdayContent = UNMutableNotificationContent()
                tuesdayContent.title = item.tuesdayHeader
                tuesdayContent.body = item.tuesdayBody
                tuesdayContent.sound = .default
                tuesdayContent.userInfo = ["type": "dictionary", "term": item.term, "day": "tuesday", "week": weekNumber]

                let triggerComps = calendar.dateComponents([.year, .month, .day, .hour, .minute], from: tuesdayDate)
                let trigger = UNCalendarNotificationTrigger(dateMatching: triggerComps, repeats: false)
                let reqId = "lokus_dict_w\(weekNumber)_tue"
                let request = UNNotificationRequest(identifier: reqId, content: tuesdayContent, trigger: trigger)
                center.add(request)
            }

            // Cuma Günü Sabah 10:00 (Weekday: 6, Hour: 10, Minute: 0)
            var fridayComps = calendar.dateComponents([.yearForWeekOfYear, .weekOfYear], from: targetWeekDate)
            fridayComps.weekday = 6
            fridayComps.hour = 10
            fridayComps.minute = 0

            if let fridayDate = calendar.date(from: fridayComps), fridayDate > now {
                let fridayContent = UNMutableNotificationContent()
                fridayContent.title = item.fridayHeader
                fridayContent.body = item.fridayBody
                fridayContent.sound = .default
                fridayContent.userInfo = ["type": "dictionary", "term": item.term, "day": "friday", "week": weekNumber]

                let triggerComps = calendar.dateComponents([.year, .month, .day, .hour, .minute], from: fridayDate)
                let trigger = UNCalendarNotificationTrigger(dateMatching: triggerComps, repeats: false)
                let reqId = "lokus_dict_w\(weekNumber)_fri"
                let request = UNNotificationRequest(identifier: reqId, content: fridayContent, trigger: trigger)
                center.add(request)
            }
        }
    }
}
