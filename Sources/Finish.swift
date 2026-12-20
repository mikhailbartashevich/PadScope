import Foundation

/// A DualSense serial number encodes its original shell in characters five and six.
/// Only the two-character finish code is kept. Unknown editions remain unclassified.
enum Finish: String, Codable, CaseIterable, Identifiable {
    case white = "00"
    case midnight = "01"
    case cosmic = "02"
    case nova = "03"
    case galactic = "04"
    case starlight = "05"
    case camouflage = "06"
    case volcanic = "07"
    case silver = "08"
    case cobalt = "09"
    case teal = "10"
    case indigo = "11"
    case pearl = "12"
    case techno = "13"
    case remix = "14"
    case rhythm = "15"
    case anniversary = "30"
    case ragnarok = "Z1"
    case spider = "Z2"
    case astro = "Z3"
    case fortnite = "Z4"
    case wilds = "Z5"
    case lastOfUs = "Z6"
    case yoteiGold = "Z7"
    case yoteiBlack = "Z8"
    case spartan = "ZA"
    case iconBlue = "ZB"
    case joyful = "ZC"
    case marathon = "ZD"
    case genshin = "ZE"
    case firstLight = "ZF"
    case gtaBlack = "ZH"
    case gtaWhite = "ZI"
    case wolverineYellow = "ZJ"
    case wolverineSilver = "ZK"
    case granTurismo = "ZM"

    var id: String { rawValue }
    var isEdition: Bool { rawValue.hasPrefix("Z") || self == .anniversary }
    var name: String {
        switch self {
        case .white: L.text("White", "Белый")
        case .midnight: "Midnight Black"
        case .cosmic: "Cosmic Red"
        case .nova: "Nova Pink"
        case .galactic: "Galactic Purple"
        case .starlight: "Starlight Blue"
        case .camouflage: "Grey Camouflage"
        case .volcanic: "Volcanic Red"
        case .silver: "Sterling Silver"
        case .cobalt: "Cobalt Blue"
        case .teal: "Chroma Teal"
        case .indigo: "Chroma Indigo"
        case .pearl: "Chroma Pearl"
        case .techno: "Techno Red"
        case .remix: "Remix Green"
        case .rhythm: "Rhythm Blue"
        case .anniversary: "30th Anniversary"
        case .ragnarok: "God of War Ragnarök"
        case .spider: "Spider-Man 2"
        case .astro: "Astro Bot"
        case .fortnite: "Fortnite"
        case .wilds: "Monster Hunter Wilds"
        case .lastOfUs: "The Last of Us"
        case .yoteiGold: "Ghost of Yōtei Gold"
        case .yoteiBlack: "Ghost of Yōtei Black"
        case .spartan: "God of War 20th Anniversary"
        case .iconBlue: "Icon Blue"
        case .joyful: "Astro Bot Joyful"
        case .marathon: "Marathon"
        case .genshin: "Genshin Impact"
        case .firstLight: "007 First Light"
        case .gtaBlack: "GTA VI Black"
        case .gtaWhite: "GTA VI White"
        case .wolverineYellow: "Wolverine Battle Yellow"
        case .wolverineSilver: "Wolverine Adamantium"
        case .granTurismo: "Gran Turismo"
        }
    }

    static func decode(report: [UInt8]) -> Finish? {
        guard report.count >= 10, report.starts(with: [0x81, 1, 19, 2]),
            report[4...9].allSatisfy({ (48...57).contains($0) || (65...90).contains($0) })
        else { return nil }
        return Finish(rawValue: String(decoding: report[8...9], as: UTF8.self))
    }
}
