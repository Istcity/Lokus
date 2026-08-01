// MIT License
// Copyright (c) 2025 Sinan Nergiz — Lokus

import Foundation

/// Emlak / imar / tapu terimi.
struct RealEstateGlossaryTerm: Identifiable, Hashable {
    let id: String
    let term: String
    let definition: String

    var sortLetter: String {
        let trimmed = term.trimmingCharacters(in: .whitespaces)
        guard let first = trimmed.first else { return "#" }
        let upper = String(first).uppercased(with: Locale(identifier: "tr_TR"))
        let letters = "ABCÇDEFGĞHIİJKLMNOÖPRSŞTUÜVYZ"
        return letters.contains(upper) ? upper : "#"
    }
}

/// Emlak piyasası terimler sözlüğü.
enum RealEstateGlossary {
    static let allTerms: [RealEstateGlossaryTerm] = [
        .init(id: "ada", term: "Ada", definition: "Kadastroda bir veya birden fazla parseli içeren, yollarla çevrili arazi bloğu."),
        .init(id: "arazi", term: "Arazi", definition: "Tapuda tarım / tarla niteliğindeki taşınmaz. İmarlı arsadan farklı olarak yapılaşma hakkı sınırlı olabilir."),
        .init(id: "arsa", term: "Arsa", definition: "İmar planında yapılaşmaya açılmış toprak parçası. Genellikle belediye sınırları içinde yer alır."),
        .init(id: "arsa-payi", term: "Arsa Payı", definition: "Kat mülkiyetinde her bağımsız bölümün ana taşınmazdaki ortak mülkiyet payı."),
        .init(id: "beyan", term: "Beyan", definition: "Tapu siciline işlenen açıklayıcı kayıt (ör. yönetim planı, cins değişikliği notu)."),
        .init(id: "cadde", term: "Cephe / Cadde Cephesi", definition: "Parselin yola bakan kenarı. Ticari değer ve imar emsalini etkileyebilir."),
        .init(id: "cins-tashihi", term: "Cins Tashihi", definition: "Tapudaki niteliğin (arsa, tarla, kargir ev vb.) fiili duruma uygun güncellenmesi."),
        .init(id: "cap", term: "Çap (İmar Durumu)", definition: "Belediyenin parsel için verdiği, imar koşullarını gösteren resmi belge."),
        .init(id: "ekspertiz", term: "Ekspertiz", definition: "Lisanslı uzman tarafından yapılan taşınmaz değer tespiti. Kredi ve satışta kullanılır."),
        .init(id: "emsal", term: "Emsal (KAKS)", definition: "İnşaat hakkı oranı. Arsa alanı × emsal = toplam inşaat alanı (kabaca). KAKS ile aynı anlamda kullanılır."),
        .init(id: "feragat", term: "Feragat", definition: "Bir haktan veya talepten vazgeçme. Noter veya ilgili mercide şekil şartına bağlı olabilir."),
        .init(id: "haciz", term: "Haciz", definition: "Borç nedeniyle tapuya işlenen takip şerhi. Satış ve devri engelleyebilir."),
        .init(id: "hisseli", term: "Hisseli Tapu", definition: "Birden fazla malikin paylı mülkiyeti. Pay satışı ve kullanımda özel kurallar vardır."),
        .init(id: "ifraz", term: "İfraz", definition: "Bir parselin daha küçük parsellere bölünmesi işlemi."),
        .init(id: "iskan", term: "İskan (Yapı Kullanma İzni)", definition: "Yapının mevzuata uygun tamamlandığını gösteren, oturulabilirlik / kullanım belgesi."),
        .init(id: "ipotek", term: "İpotek", definition: "Alacağı güvence altına almak için tapuya konulan rehin şerhi. Çoğunlukla banka kredisi."),
        .init(id: "irtifak", term: "İrtifak Hakkı", definition: "Başkasının taşınmazı üzerinde geçit, kullanım vb. sınırlı ayni hak."),
        .init(id: "imar", term: "İmar", definition: "Yerleşim ve yapılaşmayı düzenleyen plan ve kurallar bütünü (nazım / uygulama imar planı)."),
        .init(id: "kaks", term: "KAKS", definition: "Kat Alanları Katayısı (emsal). Toplam inşaat alanının parsel alanına oranı."),
        .init(id: "kadastro", term: "Kadastro", definition: "Taşınmazların sınır, alan ve hukuki durumunun devletçe tespiti ve haritalanması."),
        .init(id: "kat-irtifaki", term: "Kat İrtifakı", definition: "İnşaat halindeyken bağımsız bölümlere verilen hak. Tamamlanınca kat mülkiyetine dönüşür."),
        .init(id: "kat-mulkiyeti", term: "Kat Mülkiyeti", definition: "Tamamlanmış yapıdaki bağımsız bölümlerin ayrı ayrı mülkiyet hakları."),
        .init(id: "kat-karsiligi", term: "Kat Karşılığı", definition: "Arsa sahibinin arsayı müteahhite verip karşılığında bağımsız bölüm aldığı inşaat modeli."),
        .init(id: "mahalle", term: "Mahalle", definition: "İlçe içinde idari yerleşim birimi. Adres ve resmî işlemlerde kullanılır."),
        .init(id: "mustakil", term: "Müstakil Tapu", definition: "Tek malike ait bağımsız tapu kaydı."),
        .init(id: "parsel", term: "Parsel", definition: "Kadastroda sınırları belirli, tapuya konu arazi parçası (ada/parsel numarası ile tanımlanır)."),
        .init(id: "rayic", term: "Rayiç Değer", definition: "Vergi / belediye işlemlerinde kullanılan resmi emlak değeri. Piyasa fiyatından farklı olabilir."),
        .init(id: "ruhsat", term: "Ruhsat (Yapı Ruhsatı)", definition: "İnşaata başlamadan önce belediyeden alınan yapı izni."),
        .init(id: "serh", term: "Şerh", definition: "Tapu siciline işlenen kısıtlayıcı veya bilgilendirici kayıt (ipotek, haciz, vefa vb.)."),
        .init(id: "taks", term: "TAKS", definition: "Taban Alanı Katayısı. Yapının oturum (zemin) alanının parsel alanına oranı."),
        .init(id: "takbis", term: "TAKBİS", definition: "Tapu ve Kadastro Bilgi Sistemi. Resmi tapu sorgularının yapıldığı elektronik sistem."),
        .init(id: "taksim", term: "Taksim", definition: "Paylı mülkiyette taşınmazın paydaşlar arasında fiilen veya hukuken paylaşılması."),
        .init(id: "tapu", term: "Tapu", definition: "Taşınmaz mülkiyetini gösteren resmi sicil kaydı / belge."),
        .init(id: "tehvid", term: "Tevhid", definition: "Birden fazla parselin tek parsele birleştirilmesi."),
        .init(id: "tkgm", term: "TKGM", definition: "Tapu ve Kadastro Genel Müdürlüğü. Tapu ve kadastro işlerinin merkezi idaresi."),
        .init(id: "yola-terk", term: "Yola Terk", definition: "İmar uygulamasında parselden yol / kamu alanı için bırakılan kısım."),
        .init(id: "yol-istirak", term: "Yol İştirak Payı", definition: "İmar yolundan faydalanan parsellerden belediyenin tahakkuk ettirdiği katılım payı."),
        .init(id: "zabita", term: "Zemin Etüdü", definition: "Yapı öncesi zemin taşıma gücü ve jeoteknik koşulların incelenmesi."),
        .init(id: "deprem-riski", term: "Deprem Riski", definition: "Fay hattı mesafesi ile coğrafi zemin çarpanının birleşik değerlendirmesi. Yumuşak/alüvyon zemin riski artırır; resmi zemin etüdü yerine geçmez."),
        .init(id: "vefa", term: "Vefa (Geri Alım) Hakkı", definition: "Satışta satıcının belirli süreyle geri alma hakkını saklı tutması; tapuya şerh edilebilir."),
        .init(id: "intifa", term: "İntifa Hakkı", definition: "Mülkiyet başkasında kalırken taşınmazdan yararlanma ve semerelerini alma hakkı."),
        .init(id: "oturu", term: "Oturum Oranı", definition: "Pratikte TAKS’ye yakın; binanın parsel üzerinde kapladığı alan oranı."),
        .init(id: "insaat-nizami", term: "İnşaat Nizamı", definition: "Ayrık / bitişik / blok gibi yapı düzeni kuralı; imar planında belirtilir."),
        .init(id: "hmax", term: "Hmax / Kat Adedi", definition: "İmar planında izin verilen maksimum yükseklik veya kat sayısı."),
        .init(id: "iskan-harci", term: "İskan Harcı", definition: "Yapı kullanma izni için ödenen belediye harcı."),
        .init(id: "emlak-vergisi", term: "Emlak Vergisi", definition: "Taşınmaz sahiplerinin belediyeye ödediği yıllık vergi; rayiç üzerinden hesaplanır."),
        .init(id: "dask", term: "DASK", definition: "Zorunlu deprem sigortası. Satış ve kredi işlemlerinde aranır."),
        .init(id: "yapi-denetim", term: "Yapı Denetim", definition: "İnşaatın mevzuata uygunluğunu denetleyen özel kuruluş süreci."),
        .init(id: "iskanli", term: "İskanlı / İskansız", definition: "İskanlı: oturmaya uygun resmi izni var. İskansız: resmi kullanım izni alınmamış yapı."),
        .init(id: "kat-irtifakli", term: "Kat İrtifaklı Satış", definition: "İnşaat bitmeden bağımsız bölümün satılması; risk profili kat mülkiyetinden farklıdır."),
        .init(id: "payli-mulkiyet", term: "Paylı Mülkiyet", definition: "Birden fazla kişinin aynı taşınmazda paylarının olması (hisseli)."),
        .init(id: "elbirligi", term: "Elbirliği Mülkiyeti", definition: "Miras vb. durumlarda paylar ayrılmadan ortak mülkiyet; tasarruf kısıtlı olabilir."),
        .init(id: "kamulastirma", term: "Kamulaştırma", definition: "Kamu yararı için taşınmaza devletçe el koyma süreci; tapuya şerh düşebilir."),
        .init(id: "on-satis", term: "Ön Satış / Satış Vaadi", definition: "Kesin tapu devrinden önce yapılan vaat; şartları sözleşmeyle belirlenir, tapuda tescil şart değildir."),
        .init(id: "noter", term: "Noter Onayı", definition: "Bazı sözleşmelerin resmiyet kazanması için noter huzurunda düzenlenmesi / onaylanması.")
    ]

    static var sorted: [RealEstateGlossaryTerm] {
        allTerms.sorted {
            $0.term.compare($1.term, options: [.caseInsensitive], locale: Locale(identifier: "tr_TR")) == .orderedAscending
        }
    }

    static func sections(filteredBy query: String) -> [(letter: String, terms: [RealEstateGlossaryTerm])] {
        let q = query.trimmingCharacters(in: .whitespacesAndNewlines)
        let base: [RealEstateGlossaryTerm]
        if q.isEmpty {
            base = sorted
        } else {
            base = sorted.filter {
                $0.term.localizedCaseInsensitiveContains(q)
                    || $0.definition.localizedCaseInsensitiveContains(q)
            }
        }
        let grouped = Dictionary(grouping: base, by: \.sortLetter)
        return grouped.keys.sorted {
            if $0 == "#" { return false }
            if $1 == "#" { return true }
            return $0.compare($1, options: [.caseInsensitive], locale: Locale(identifier: "tr_TR")) == .orderedAscending
        }.map { letter in
            (letter, grouped[letter] ?? [])
        }
    }
}
