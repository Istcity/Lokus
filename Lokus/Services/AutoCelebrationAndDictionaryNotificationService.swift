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

    private func scheduleFiveYearHolidays(center: UNUserNotificationCenter) {
        let events = generateFiveYearHolidayCalendar()
        let now = Date()
        let cal = Calendar.current

        for event in events {
            var comps = DateComponents()
            comps.year = event.year
            comps.month = event.month
            comps.day = event.day
            comps.hour = 10 // Sabah tam 10:00
            comps.minute = 0
            comps.timeZone = .current

            guard let eventDate = cal.date(from: comps), eventDate > now else { continue }

            let content = UNMutableNotificationContent()
            content.title = event.title
            content.body = event.body
            content.sound = .default
            content.userInfo = ["type": "celebration", "id": event.id, "year": event.year]

            let trigger = UNCalendarNotificationTrigger(dateMatching: comps, repeats: false)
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

    // MARK: - 2. Haftada 2 Gün "Tapu & Gayrimenkul Sözlüğü" (Salı & Cuma — Sabah 10:00)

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
        )
    ]

    private func scheduleTapuDictionaryWeeklyNotifications(center: UNUserNotificationCenter) {
        // Salı Günü Sabah 10:00 (Weekday: 3, Hour: 10, Minute: 0)
        // Cuma Günü Sabah 10:00 (Weekday: 6, Hour: 10, Minute: 0)

        // İlk terim referansı ile tekrarlayan trigger
        if let first = dictionaryBank.first {
            // Salı
            var tuesdayComps = DateComponents()
            tuesdayComps.weekday = 3
            tuesdayComps.hour = 10
            tuesdayComps.minute = 0

            let tuesdayContent = UNMutableNotificationContent()
            tuesdayContent.title = first.tuesdayHeader
            tuesdayContent.body = first.tuesdayBody
            tuesdayContent.sound = .default
            tuesdayContent.userInfo = ["type": "dictionary", "term": first.term, "day": "tuesday"]

            let tuesdayTrigger = UNCalendarNotificationTrigger(dateMatching: tuesdayComps, repeats: true)
            let tuesdayRequest = UNNotificationRequest(
                identifier: "lokus_dict_tuesday",
                content: tuesdayContent,
                trigger: tuesdayTrigger
            )
            center.add(tuesdayRequest)

            // Cuma
            var fridayComps = DateComponents()
            fridayComps.weekday = 6
            fridayComps.hour = 10
            fridayComps.minute = 0

            let fridayContent = UNMutableNotificationContent()
            fridayContent.title = first.fridayHeader
            fridayContent.body = first.fridayBody
            fridayContent.sound = .default
            fridayContent.userInfo = ["type": "dictionary", "term": first.term, "day": "friday"]

            let fridayTrigger = UNCalendarNotificationTrigger(dateMatching: fridayComps, repeats: true)
            let fridayRequest = UNNotificationRequest(
                identifier: "lokus_dict_friday",
                content: fridayContent,
                trigger: fridayTrigger
            )
            center.add(fridayRequest)
        }
    }
}
