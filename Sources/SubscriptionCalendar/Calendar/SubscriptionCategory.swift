import UIKit

nonisolated enum SubscriptionCategory: String, Codable, CaseIterable, Sendable {
    case music, video, gaming, reading, fitness, cloudStorage, software
    case wellness, learning, news, delivery, internet, travel, membership, home, unknown

    var label: String {
        switch self {
        case .cloudStorage: "Cloud storage"
        case .unknown: "Initial"
        default: rawValue.capitalized
        }
    }

    var symbol: String? {
        switch self {
        case .music: "music.note"
        case .video: "play.rectangle.fill"
        case .gaming: "gamecontroller.fill"
        case .reading: "book.fill"
        case .fitness: "dumbbell.fill"
        case .cloudStorage: "cloud.fill"
        case .software: "app.badge.fill"
        case .wellness: "leaf.fill"
        case .learning: "graduationcap.fill"
        case .news: "newspaper.fill"
        case .delivery: "shippingbox.fill"
        case .internet: "wifi"
        case .travel: "airplane"
        case .membership: "person.2.fill"
        case .home: "house.fill"
        case .unknown: nil
        }
    }
}

nonisolated struct SubscriptionMerchant: Hashable, Sendable {
    let name: String

    init(_ label: String) {
        name = Self.clean(label)
    }

    private static func clean(_ value: String) -> String {
        guard !value.isEmpty else { return "" }
        return String(value.prefix(128))
            .replacing(#/\b(?:1[ .-]?)?\(?[0-9]{3}\)?[ .-][0-9]{3}[ .-][0-9]{4}\b/#, with: " ")
            .replacing(#/[0-9]{4,}/#, with: " ")
            .split(whereSeparator: { $0.isWhitespace || $0.isNewline })
            .joined(separator: " ")
            .trimmingCharacters(in: CharacterSet.whitespaces.union(CharacterSet(charactersIn: "#*-/")))
            .lowercased()
    }

    var isUsable: Bool {
        !["", "unknown", "uncategorized", "payment", "purchase", "debit", "credit", "transfer", "n/a"].contains(name)
            && name.contains(where: \.isLetter)
    }

    var fallback: SubscriptionCategory {
        let words = Set(name.split(whereSeparator: { !$0.isLetter }).map(String.init))
        let service: SubscriptionCategory
        if !words.isDisjoint(with: ["gym", "fitness", "yoga", "pilates", "workout"]) { service = .fitness }
        else if !words.isDisjoint(with: ["software", "productivity"]) { service = .software }
        else if !words.isDisjoint(with: ["cloud", "icloud", "storage", "backup"]) { service = .cloudStorage }
        else if !words.isDisjoint(with: ["music", "audio", "podcast"]) { service = .music }
        else if !words.isDisjoint(with: ["game", "games", "gaming"]) { service = .gaming }
        else if !words.isDisjoint(with: ["video", "streaming", "movies", "tv"]) { service = .video }
        else if !words.isDisjoint(with: ["news", "newspaper", "journalism"]) { service = .news }
        else if !words.isDisjoint(with: ["education", "learning", "courses"]) { service = .learning }
        else if !words.isDisjoint(with: ["wellness", "meditation"]) { service = .wellness }
        else if !words.isDisjoint(with: ["reading", "books", "audiobooks"]) { service = .reading }
        else if !words.isDisjoint(with: ["delivery", "shipping"]) { service = .delivery }
        else if !words.isDisjoint(with: ["broadband", "internet"]) { service = .internet }
        else if words.contains("membership") { service = .membership }
        else { service = .unknown }

        return service
    }
}

/// Keep the build 8 category for older calendars and the existing month breakdown.
extension SubscriptionCategory {
    var renewalKind: RenewalKind {
        switch self {
        case .music: .music
        case .video: .film
        case .gaming: .games
        case .reading, .news, .learning: .books
        case .fitness, .wellness: .fitness
        case .cloudStorage, .internet: .cloud
        case .software: .tools
        case .travel: .travel
        case .home, .delivery: .home
        case .membership, .unknown: .membership
        }
    }
}

extension Renewal {
    var savedIcon: SubscriptionCategory? {
        if let iconKey { return SubscriptionCategory(rawValue: iconKey) }
        switch kind {
        case .music: return .music
        case .film: return .video
        case .books: return .reading
        case .fitness: return .fitness
        case .cloud: return .cloudStorage
        case .tools: return .software
        case .home: return .home
        case .games: return .gaming
        case .travel: return .travel
        case .membership: return .membership
        }
    }
}

/// Deterministic and offline on all supported OS versions.
struct SubscriptionReview {
    var logos: [Renewal.ID: UIImage] = [:]

    func icon(for name: String) -> SubscriptionCategory {
        SubscriptionMerchant(name).fallback
    }

    func icon(for plan: Renewal) -> SubscriptionCategory {
        plan.savedIcon ?? icon(for: plan.name)
    }

    func logo(for plan: Renewal) -> UIImage? {
        plan.hidesLogo == true ? nil : logos[plan.id]
    }
}
