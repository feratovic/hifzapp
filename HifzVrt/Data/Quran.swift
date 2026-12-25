import Foundation

/// Static Mushaf data: surah names (Bosnian transliteration), ayah counts,
/// start pages (Medina mushaf, 604 pages) and juz start pages.
enum Quran {
    static let names: [String] = [
        "El-Fatiha","El-Bekare","Ali Imran","En-Nisa","El-Maide","El-En’am","El-A’raf","El-Enfal","Et-Tevbe","Junus",
        "Hud","Jusuf","Er-Ra’d","Ibrahim","El-Hidžr","En-Nahl","El-Isra","El-Kehf","Merjem","Ta-Ha",
        "El-Enbija","El-Hadždž","El-Mu’minun","En-Nur","El-Furkan","Eš-Šu’ara","En-Neml","El-Kasas","El-Ankebut","Er-Rum",
        "Lukman","Es-Sedžda","El-Ahzab","Sebe’","Fatir","Ja-Sin","Es-Saffat","Sad","Ez-Zumer","Gafir",
        "Fussilet","Eš-Šura","Ez-Zuhruf","Ed-Duhan","El-Džasije","El-Ahkaf","Muhammed","El-Feth","El-Hudžurat","Kaf",
        "Ez-Zarijat","Et-Tur","En-Nedžm","El-Kamer","Er-Rahman","El-Vaki’a","El-Hadid","El-Mudžadele","El-Hašr","El-Mumtehine",
        "Es-Saff","El-Džumu’a","El-Munafikun","Et-Tegabun","Et-Talak","Et-Tahrim","El-Mulk","El-Kalem","El-Hakka","El-Me’aridž",
        "Nuh","El-Džinn","El-Muzzemmil","El-Muddessir","El-Kijame","El-Insan","El-Murselat","En-Nebe’","En-Nazi’at","Abese",
        "Et-Tekvir","El-Infitar","El-Mutaffifin","El-Inšikak","El-Burudž","Et-Tarik","El-A’la","El-Gašija","El-Fedžr","El-Beled",
        "Eš-Šems","El-Lejl","Ed-Duha","Eš-Šerh","Et-Tin","El-Alek","El-Kadr","El-Bejjine","Ez-Zelzele","El-Adijat",
        "El-Kari’a","Et-Tekasur","El-Asr","El-Humeze","El-Fil","Kurejš","El-Ma’un","El-Kevser","El-Kafirun","En-Nasr",
        "El-Mesed","El-Ihlas","El-Felek","En-Nas"
    ]

    static let ayahs: [Int] = [
        7,286,200,176,120,165,206,75,129,109,123,111,43,52,99,128,111,110,98,135,
        112,78,118,64,77,227,93,88,69,60,34,30,73,54,45,83,182,88,75,85,
        54,53,89,59,37,35,38,29,18,45,60,49,62,55,78,96,29,22,24,13,
        14,11,11,18,12,12,30,52,52,44,28,28,20,56,40,31,50,40,46,42,
        29,19,36,25,22,17,19,26,30,20,15,21,11,8,8,19,5,8,8,11,
        11,8,3,9,5,4,7,3,6,3,5,4,5,6
    ]

    static let startPage: [Int] = [
        1,2,50,77,106,128,151,177,187,208,221,235,249,255,262,267,282,293,305,312,
        322,332,342,350,359,367,377,385,396,404,411,415,418,428,434,440,446,453,458,467,
        477,483,489,496,499,502,507,511,515,518,520,523,526,528,531,534,537,542,545,549,
        551,553,554,556,558,560,562,564,566,568,570,572,574,575,577,578,580,582,583,585,
        586,587,587,589,590,591,591,592,593,594,595,595,596,596,597,597,598,598,599,599,
        600,600,601,601,601,602,602,602,603,603,603,604,604,604
    ]

    /// Start page of each juz, plus 605 as the end marker (31 values).
    static let juzPage: [Int] = [1,22,42,62,82,102,121,142,162,182,201,222,242,262,282,302,322,342,362,382,402,422,442,462,482,502,522,542,562,582,605]

    /// Fractional start positions so surahs sharing a page split it (115 values, last = 605).
    static let pos: [Double] = {
        var p = [Double](repeating: 0, count: 115)
        var i = 0
        while i < 114 {
            var j = i
            while j + 1 < 114 && startPage[j + 1] == startPage[i] { j += 1 }
            let k = j - i + 1
            for t in 0..<k { p[i + t] = Double(startPage[i]) + Double(t) / Double(k) }
            i = j + 1
        }
        p[114] = 605
        return p
    }()

    /// Length of each surah in pages.
    static let pages: [Double] = (0..<114).map { max(0.25, pos[$0 + 1] - pos[$0]) }

    /// Surah numbers (1-based) that fall into each juz (index 0 = juz 1).
    static let juzSurahs: [[Int]] = (1...30).map { j in
        let a = Double(juzPage[j - 1]), b = Double(juzPage[j])
        return (0..<114).filter { pos[$0] < b && pos[$0 + 1] > a }.map { $0 + 1 }
    }

    /// Common English transliterations, used when the app is in English.
    static let namesEN: [String] = [
        "Al-Fatihah","Al-Baqarah","Aal-Imran","An-Nisa","Al-Ma’idah","Al-An’am","Al-A’raf","Al-Anfal","At-Tawbah","Yunus",
        "Hud","Yusuf","Ar-Ra’d","Ibrahim","Al-Hijr","An-Nahl","Al-Isra","Al-Kahf","Maryam","Ta-Ha",
        "Al-Anbiya","Al-Hajj","Al-Mu’minun","An-Nur","Al-Furqan","Ash-Shu’ara","An-Naml","Al-Qasas","Al-Ankabut","Ar-Rum",
        "Luqman","As-Sajdah","Al-Ahzab","Saba","Fatir","Ya-Sin","As-Saffat","Sad","Az-Zumar","Ghafir",
        "Fussilat","Ash-Shura","Az-Zukhruf","Ad-Dukhan","Al-Jathiyah","Al-Ahqaf","Muhammad","Al-Fath","Al-Hujurat","Qaf",
        "Adh-Dhariyat","At-Tur","An-Najm","Al-Qamar","Ar-Rahman","Al-Waqi’ah","Al-Hadid","Al-Mujadilah","Al-Hashr","Al-Mumtahanah",
        "As-Saff","Al-Jumu’ah","Al-Munafiqun","At-Taghabun","At-Talaq","At-Tahrim","Al-Mulk","Al-Qalam","Al-Haqqah","Al-Ma’arij",
        "Nuh","Al-Jinn","Al-Muzzammil","Al-Muddaththir","Al-Qiyamah","Al-Insan","Al-Mursalat","An-Naba","An-Nazi’at","Abasa",
        "At-Takwir","Al-Infitar","Al-Mutaffifin","Al-Inshiqaq","Al-Buruj","At-Tariq","Al-A’la","Al-Ghashiyah","Al-Fajr","Al-Balad",
        "Ash-Shams","Al-Layl","Ad-Duha","Ash-Sharh","At-Tin","Al-Alaq","Al-Qadr","Al-Bayyinah","Az-Zalzalah","Al-Adiyat",
        "Al-Qari’ah","At-Takathur","Al-Asr","Al-Humazah","Al-Fil","Quraysh","Al-Ma’un","Al-Kawthar","Al-Kafirun","An-Nasr",
        "Al-Masad","Al-Ikhlas","Al-Falaq","An-Nas"
    ]

    static func name(_ n: Int) -> String { Lang.isEN ? namesEN[n - 1] : names[n - 1] }

    static func arabicNumber(_ n: Int) -> String {
        let digits = Array("٠١٢٣٤٥٦٧٨٩")
        return String(String(n).compactMap { c in c.wholeNumberValue.map { digits[$0] } })
    }
}
