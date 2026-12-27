import Foundation

// MARK: - Données

struct Limit: Codable, Equatable {
    var id: String
    var name: String
    var pct: Double
    var reset: Date?
    var span: TimeInterval // durée de la fenêtre, 0 si inconnue

    var isSession: Bool { span == 5 * 3600 }
    var isWeek: Bool { span == 168 * 3600 }
    /// « session », « week » (tous les modèles) ou « model » (Opus, Sonnet…) : sert à choisir les jauges affichées.
    var kind: String {
        if isSession { return "session" }
        let low = id.lowercased()
        return isWeek && (low.contains("all") || !low.contains("(")) ? "week" : "model"
    }
}

struct Pace {
    var elapsed: Double?
    var text: String?
    var risk = false
    var hit: Date? // moment où la limite serait atteinte
}

/// Fréquence de lecture choisie dans les réglages, 5 minutes par défaut.
var refreshMinutes: Int {
    let m = UserDefaults.standard.integer(forKey: "refreshMinutes")
    return m > 0 ? m : 5
}
/// Au-delà, les chiffres affichés ne sont plus fiables : 15 minutes, ou trois lectures manquées si elles sont plus espacées.
/// Quand l'app espace ses lectures pour économiser l'énergie, le seuil s'espace d'autant.
var staleAfter: TimeInterval { Double(max(15, 3 * refreshMinutes * currentEnergyFactor)) * 60 }
func isStale(_ updated: Date?, now: Date) -> Bool {
    updated.map { now.timeIntervalSince($0) > staleAfter } ?? true
}

enum Reading {
    case ok([Limit])
    case fail(String, Problem?)
}

/// Ce qui empêche la lecture, quand l'app sait proposer la solution.
enum Problem {
    case noCLI    // Claude Code n'est pas installé
    case login    // pas connecté, ou connexion expirée
    case noLimits // connecté avec une clé API : pas de limites d'abonnement
}

/// La sortie de Claude Code parle-t-elle d'une connexion absente ou expirée ?
func looksLikeLoginProblem(_ text: String) -> Bool {
    let low = text.lowercased()
    return ["/login", "not logged in", "log in", "logged out", "oauth", "expired", "authentication", "invalid api key", "unauthorized"]
        .contains { low.contains($0) }
}

/// Français si c'est la langue préférée du Mac, anglais sinon.
var french = Locale.preferredLanguages.first?.hasPrefix("fr") ?? false
func tr(_ fr: String, _ en: String) -> String { french ? fr : en }

/// Formateurs gardés d'un affichage à l'autre : en créer un est coûteux, et le widget en demande plusieurs par seconde.
private var formatters: [String: DateFormatter] = [:]
private let formattersLock = NSLock()

func localDate(_ date: Date, _ template: String) -> String {
    // En anglais, la langue est forcée mais la région du Mac garde son format d'heure (12 h ou 24 h).
    let locale = french ? "fr_FR" : "en_" + (Locale.current.region?.identifier ?? "US")
    formattersLock.lock()
    defer { formattersLock.unlock() }
    let key = locale + "|" + template
    if let f = formatters[key] { return f.string(from: date) }
    let f = DateFormatter()
    f.locale = Locale(identifier: locale)
    f.setLocalizedDateFormatFromTemplate(template)
    formatters[key] = f
    return f.string(from: date)
}
func hour(_ d: Date) -> String { localDate(d, "jmm") }
func day(_ d: Date) -> String { localDate(d, "EEEjmm") }
func percent(_ value: Double) -> String { "\(Int(value.rounded()))" + tr(" %", "%") }
func resetText(_ d: Date) -> String { tr("remise à zéro ", "resets ") + day(d) }

func remaining(_ seconds: TimeInterval) -> String {
    let m = max(0, Int((seconds / 60).rounded()))
    let d = m / 1440, h = (m % 1440) / 60
    if d > 0 { return tr("\(d) j \(h) h", "\(d)d \(h)h") }
    if h > 0 { return "\(h)" + tr(" h ", "h ") + String(format: "%02d", m % 60) }
    return "\(m) min"
}

func groups(_ pattern: String, _ text: String) -> [String?]? {
    guard let re = try? NSRegularExpression(pattern: pattern, options: [.caseInsensitive]),
          let m = re.firstMatch(in: text, range: NSRange(text.startIndex..., in: text)) else { return nil }
    return (0..<m.numberOfRanges).map { i in
        Range(m.range(at: i), in: text).map { String(text[$0]) }
    }
}

/// "Dec 20 at 6:59am (Europe/Paris)" ou "6:59pm (Europe/Paris)"
func parseReset(_ text: String, now: Date) -> Date? {
    let pattern = #"(?:([a-z]{3})[a-z]* (\d{1,2})(?:, \d{4})?,?(?: at)? )?(\d{1,2})(?::(\d\d))?\s*([ap]m)(?:\s*\(([^)]+)\))?"#
    guard let g = groups(pattern, text), let h = g[3].flatMap({ Int($0) }), let half = g[5] else { return nil }
    var cal = Calendar(identifier: .gregorian)
    if let zone = g[6] {
        guard let tz = TimeZone(identifier: zone) else { return nil }
        cal.timeZone = tz
    }
    var c = cal.dateComponents([.year, .month, .day], from: now)
    c.hour = h % 12 + (half.lowercased() == "pm" ? 12 : 0)
    c.minute = g[4].flatMap { Int($0) } ?? 0
    if let month = g[1], let d = g[2].flatMap({ Int($0) }) {
        let names = ["jan", "feb", "mar", "apr", "may", "jun", "jul", "aug", "sep", "oct", "nov", "dec"]
        guard let i = names.firstIndex(of: month.lowercased()) else { return nil }
        c.month = i + 1
        c.day = d
        guard let date = cal.date(from: c) else { return nil }
        if date < now.addingTimeInterval(-180 * 86400) {
            c.year = (c.year ?? 0) + 1
            return cal.date(from: c)
        }
        return date
    }
    guard let date = cal.date(from: c) else { return nil }
    return date < now.addingTimeInterval(-60) ? cal.date(byAdding: .day, value: 1, to: date) : date
}

func parseUsage(_ text: String, now: Date) -> [Limit] {
    var out: [Limit] = []
    for line in text.components(separatedBy: "\n") {
        guard let g = groups(#"^\s*([^:%]+):\s*(\d+(?:\.\d+)?)% used(?:.*?resets\s+(.+))?"#, line),
              let raw = g[1]?.trimmingCharacters(in: .whitespaces),
              let pct = g[2].flatMap({ Double($0) }) else { continue }
        let low = raw.lowercased()
        let session = low.contains("session"), week = low.contains("week")
        var name = raw
        if session {
            name = "Session"
        } else if week {
            let scope = groups(#"\(([^)]+)\)"#, raw)?[1] ?? "all"
            name = scope.lowercased().contains("all")
                ? tr("Semaine", "Week") : tr("Semaine, ", "Week, ") + scope.replacingOccurrences(of: " only", with: "")
        }
        out.append(Limit(id: raw, name: name, pct: pct,
                         reset: g[3].flatMap { parseReset($0, now: now) },
                         span: session ? 5 * 3600 : week ? 168 * 3600 : 0))
    }
    return out.filter { $0.isSession } + out.filter { !$0.isSession }
}

/// Limite bientôt atteinte au rythme actuel : moins d'une heure pour la session, moins d'un jour pour la semaine.
func hitSoon(_ l: Limit, now: Date) -> Date? {
    guard let hit = pace(l, now: now).hit, let reset = l.reset, reset.timeIntervalSince(hit) > 300,
          hit.timeIntervalSince(now) <= (l.isWeek ? 86400 : 3600) else { return nil }
    return hit
}

func describe(_ l: Limit) -> String {
    l.name + tr(" : ", ": ") + percent(l.pct) + (l.reset.map { ", " + resetText($0) } ?? "")
}

/// Heures calmes : de `from` h à `to` h, en passant minuit si besoin (22 h à 8 h).
func isQuiet(_ date: Date, from: Int, to: Int) -> Bool {
    guard from != to else { return false }
    let h = Calendar.current.component(.hour, from: date)
    return from < to ? (h >= from && h < to) : (h >= from || h < to)
}

/// Semaine terminée à archiver, [début, pourcentage final], quand la fenêtre de la semaine a changé entre deux relevés.
func finishedWeek(old: Limit?, new: Limit?, history: [[Double]], now: Date) -> [Double]? {
    guard let o = old, let r = o.reset, o.span > 0, let n = new else { return nil }
    if let next = n.reset {
        guard abs(next.timeIntervalSince(r)) > 3600 else { return nil }
    } else if r > now {
        return nil
    }
    let start = r.addingTimeInterval(-o.span).timeIntervalSince1970
    let seen = history.filter { $0.count == 2 && $0[0] >= start && $0[0] <= r.timeIntervalSince1970 }.map { $0[1] }
    return [start, ([o.pct] + seen).max() ?? o.pct]
}

/// Palier d'alerte atteint : 0, le premier seuil ou le second.
func alertStep(_ pct: Double, low: Int, high: Int) -> Int {
    pct >= Double(high) ? high : pct >= Double(low) ? low : 0
}

/// Projection au rythme moyen depuis le début de la fenêtre.
func pace(_ l: Limit, now: Date) -> Pace {
    var p = Pace()
    if l.pct >= 100 { p.text = tr("Limite atteinte", "Limit reached") }
    guard let reset = l.reset, l.span > 0 else { return p }
    let e = min(1, max(0, 1 - reset.timeIntervalSince(now) / l.span))
    p.elapsed = e
    guard l.pct < 100, l.pct > 0, e >= 0.1 else { return p }
    let final = l.pct / e
    if final >= 100 {
        p.risk = true
        let hit = now.addingTimeInterval((100 - l.pct) / l.pct * e * l.span)
        p.hit = hit
        p.text = tr("À ce rythme, limite vers ", "At this pace, limit around ") + (l.isWeek ? day(hit) : hour(hit))
    } else {
        p.text = tr("À ce rythme, ", "At this pace, ") + percent(final) + tr(" à la fin", " by the end")
    }
    return p
}
