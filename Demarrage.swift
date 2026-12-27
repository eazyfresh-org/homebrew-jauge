import AppKit
import ServiceManagement
import SwiftUI

// MARK: - Démarrage

func selfTest() -> Bool {
    let iso = ISO8601DateFormatter()
    let now = iso.date(from: "2026-12-17T16:55:00Z")!
    let dates = [("Dec 20 at 6:59am (UTC)", "2026-12-20T06:59:00Z"), ("Jan 2 at 8pm (Europe/Paris)", "2027-01-02T19:00:00Z"),
                 ("7:30pm (Europe/Paris)", "2026-12-17T18:30:00Z"), ("2am (Europe/Paris)", "2026-12-18T01:00:00Z")]
    for (text, expected) in dates where parseReset(text, now: now) != iso.date(from: expected) {
        print("Échec du test : \(text)")
        return false
    }
    let sample = "Current week (all models): 41% used · resets Dec 20 at 8am (Europe/Paris)\nCurrent session: 23% used · resets 7:30pm (Europe/Paris)\nCurrent week (Opus): 8% used\n91% of your usage was at >150k context"
    for (language, expected) in [(true, ["Session 23", "Semaine 41", "Semaine, Opus 8"]), (false, ["Session 23", "Week 41", "Week, Opus 8"])] {
        french = language
        let names = parseUsage(sample, now: now).map { "\($0.name) \(Int($0.pct))" }
        if names != expected {
            print("Échec du test : \(names)")
            return false
        }
    }
    let accounts = parseAccount(#"{"loggedIn": true, "email": "a@b.fr", "orgName": "a@b.fr's Organization"}"#) == "a@b.fr"
        && parseAccount(#"{"loggedIn": true, "email": "a@b.fr", "orgName": "Équipe"}"#) == "a@b.fr · Équipe"
        && parseAccount(#"{"loggedIn": false}"#) == nil && parseAccount("NOCLI") == nil
    if !accounts {
        print("Échec du test : lecture du compte")
        return false
    }
    func session(_ pct: Double, elapsedHours: Double) -> Limit {
        Limit(id: "s", name: "Session", pct: pct, reset: now.addingTimeInterval((5 - elapsedHours) * 3600), span: 5 * 3600)
    }
    // 70 % en 2 h : limite dans 51 min. 50 % en 2 h : dans 2 h. 30 % en 2 h : jamais.
    let soon = hitSoon(session(70, elapsedHours: 2), now: now).map { Int($0.timeIntervalSince(now) / 60) }
    if soon != 51 || hitSoon(session(50, elapsedHours: 2), now: now) != nil || hitSoon(session(30, elapsedHours: 2), now: now) != nil
        || isStale(now.addingTimeInterval(-600), now: now) || !isStale(now.addingTimeInterval(-1000), now: now) || !isStale(nil, now: now) {
        print("Échec du test : rythme ou ancien relevé")
        return false
    }
    let kinds = parseUsage(sample, now: now).map { $0.kind } == ["session", "week", "model"]
        && alertStep(79, low: 80, high: 95) == 0 && alertStep(80, low: 80, high: 95) == 80
        && alertStep(96, low: 70, high: 90) == 90 && energySelfTest(now: now)
    if !kinds {
        print("Échec du test : types de jauges, seuils d'alerte ou économie d'énergie")
        return false
    }
    var cal = Calendar.current
    cal.timeZone = .current
    let at = { (h: Int) in cal.date(bySettingHour: h, minute: 30, second: 0, of: now)! }
    let quiet = isQuiet(at(23), from: 22, to: 8) && isQuiet(at(3), from: 22, to: 8) && !isQuiet(at(12), from: 22, to: 8)
        && isQuiet(at(13), from: 12, to: 14) && !isQuiet(at(15), from: 12, to: 14) && !isQuiet(at(3), from: 5, to: 5)
    let week: TimeInterval = 168 * 3600
    let old = Limit(id: "w", name: "Semaine", pct: 70, reset: now.addingTimeInterval(-600), span: week)
    let next = Limit(id: "w", name: "Semaine", pct: 2, reset: now.addingTimeInterval(week - 600), span: week)
    let start = now.addingTimeInterval(-600 - week).timeIntervalSince1970
    let ended = finishedWeek(old: old, new: next, history: [[start + 3600, 40], [start + 7200, 82]], now: now)
    let weeks = ended == [start, 82] && finishedWeek(old: next, new: next, history: [], now: now) == nil
        && finishedWeek(old: old, new: nil, history: [], now: now) == nil
    if !quiet || !weeks {
        print("Échec du test : heures calmes ou semaines passées")
        return false
    }
    var utc = Calendar(identifier: .gregorian)
    utc.timeZone = TimeZone(identifier: "UTC")!
    // Semaine à 52 %, dont 40 % avant aujourd'hui, remise dans 3 j 7 h : 4 jours pour 60 %, soit 15 % par jour, 12 déjà utilisés.
    let dayStart = utc.startOfDay(for: now).timeIntervalSince1970
    let budgetWeek = Limit(id: "Current week (all models)", name: "Semaine", pct: 52,
                           reset: iso.date(from: "2026-12-20T06:59:00Z"), span: week)
    let budget = dailyBudget(budgetWeek, history: [[dayStart - 3600, 40], [dayStart + 3600, 45]], now: now, calendar: utc)
    let json = usageJSON(.ok([budgetWeek]), now: now)
    let extras = budget.map { $0.allowed == 15 && $0.used == 12 } == true
        && alertColor(85, low: 80, high: 95) == .systemOrange && alertColor(50, low: 80, high: 95) == nil
        && json.contains("\"kind\" : \"week\"") && json.contains("\"resets_at\" : \"2026-12-20T06:59:00Z\"")
        && scopedKey("limits", dir: "") == "limits" && scopedKey("limits", dir: "/x") == "limits@/x"
    if !extras {
        print("Échec du test : budget du jour, couleurs, JSON ou comptes")
        return false
    }
    let screen = NSRect(x: 0, y: 0, width: 1440, height: 875)
    let near = snapped(NSRect(x: 1110, y: 640, width: 300, height: 220), in: screen)
    let far = NSRect(x: 600, y: 300, width: 300, height: 220)
    let place = near.origin == NSPoint(x: 1128, y: 643) && snapped(far, in: screen) == far
        && screenArea(for: NSRect(x: 3000, y: 300, width: 300, height: 220), among: [screen]) == nil
        && screenArea(for: far, among: [screen]) == screen
        && hexString(hexColor("#CC6644") ?? .black) == "#CC6644" && hexColor("vert") == nil
        && progressStep(0) == 0 && progressStep(19.9) == 0 && progressStep(40) == 2 && progressStep(85) == 4 && progressStep(130) == 4
        && signalDue(enabled: true, last: nil, now: Date()) && !signalDue(enabled: false, last: nil, now: Date())
        && !signalDue(enabled: true, last: Date(), now: Date())
        && signalDue(enabled: true, last: Date(timeIntervalSinceNow: -2 * 86400), now: Date())
        && signalPayload(id: "x", version: "1").flatMap { String(data: $0, encoding: .utf8) } == #"{"id":"x","version":"1"}"#
        && menuColor("auto", custom: "") == nil && menuColor("perso", custom: "#00FF00") != nil
        && looksLikeLoginProblem("Invalid API key · Please run /login") && !looksLikeLoginProblem("Current session: 3% used")
    if !place {
        print("Échec du test : aimantation du widget, couleurs de l'icône ou détection de la connexion")
        return false
    }
    let versions = isNewer("1.10.0", than: "1.9") && isNewer("1.1.0", than: "1.0") && !isNewer("1.1", than: "1.1.0")
        && !isNewer("1.0.9", than: "1.1.0") && cleanVersion("v1.2.0") == "1.2.0" && cleanVersion("v1.2; rm") == nil
    if !versions { print("Échec du test : comparaison de versions") }
    return versions
}

/// Les chiffres pour un script, Raycast ou SketchyBar : `jauge-conso --json`.
func usageJSON(_ reading: Reading, now: Date) -> String {
    let iso = ISO8601DateFormatter()
    var out: [String: Any] = ["version": appVersion, "read_at": iso.string(from: now)]
    if !claudeConfigDir.isEmpty { out["config_dir"] = claudeConfigDir }
    switch reading {
    case .fail(let text, _):
        out["error"] = text
    case .ok(let limits):
        out["limits"] = limits.map { l -> [String: Any] in
            var entry: [String: Any] = ["id": l.id, "name": l.name, "kind": l.kind, "percent": l.pct]
            if let reset = l.reset { entry["resets_at"] = iso.string(from: reset) }
            if l.span > 0 { entry["window_hours"] = l.span / 3600 }
            let p = pace(l, now: now)
            if let e = p.elapsed, e >= 0.1, l.pct > 0 { entry["projected_percent"] = (l.pct / e * 10).rounded() / 10 }
            if let hit = p.hit { entry["limit_at"] = iso.string(from: hit) }
            return entry
        }
    }
    let data = (try? JSONSerialization.data(withJSONObject: out, options: [.prettyPrinted, .sortedKeys])) ?? Data("{}".utf8)
    return String(decoding: data, as: UTF8.self)
}

/// Image du README : la vraie interface, avec des valeurs d'exemple.
@MainActor
func renderPreview(to path: String) -> Bool {
    let now = Date(), week: TimeInterval = 168 * 3600
    let model = Model()
    model.now = now
    model.updated = now
    model.message = nil
    model.limits = [
        Limit(id: "s", name: "Session", pct: 42, reset: now.addingTimeInterval(2.2 * 3600), span: 5 * 3600),
        Limit(id: "Current week (all models)", name: tr("Semaine", "Week"), pct: 61, reset: now.addingTimeInterval(50 * 3600), span: week),
        Limit(id: "Current week (Opus)", name: tr("Semaine, Opus", "Week, Opus"), pct: 78, reset: now.addingTimeInterval(50 * 3600), span: week)
    ]
    // Une semaine commencée il y a 118 h, avec des jours plus ou moins chargés.
    let start = now.addingTimeInterval(50 * 3600 - week).timeIntervalSince1970
    model.history = [(10, 4), (24, 9), (30, 17), (48, 22), (56, 33), (72, 38), (80, 47), (96, 51), (104, 57)].map {
        [start + $0.0 * 3600, $0.1]
    }
    let bar = menuBarImage([(label: "5h", pct: 42), (label: tr("7j", "7d"), pct: 78)])
    let view = VStack(spacing: 18) {
        Image(nsImage: bar).renderingMode(.template).foregroundColor(.white)
            .padding(.horizontal, 14).padding(.vertical, 5)
            .background(RoundedRectangle(cornerRadius: 7).fill(Color(white: 0.16)))
        CardView(model: model, refresh: {}, hide: {}, forcedLook: "nuit")
    }
    .padding(28)
    let renderer = ImageRenderer(content: view)
    renderer.scale = 2
    guard let image = renderer.cgImage,
          let png = NSBitmapImageRep(cgImage: image).representation(using: .png, properties: [:]) else { return false }
    return (try? png.write(to: URL(fileURLWithPath: path))) != nil
}

@main
enum Main {
    @MainActor static func main() {
        let args = CommandLine.arguments
        if let i = args.firstIndex(of: "--lang"), i + 1 < args.count { french = args[i + 1] == "fr" }
        if let i = args.firstIndex(of: "--render"), i + 1 < args.count { exit(renderPreview(to: args[i + 1]) ? 0 : 1) }
        if args.contains("--version") { print(appVersion); exit(0) }
        if args.contains("--selftest") { exit(selfTest() ? 0 : 1) }
        if args.contains("--unregister") { try? SMAppService.mainApp.unregister(); exit(0) }
        if args.contains("--json") {
            let reading = fetchUsage()
            print(usageJSON(reading, now: Date()))
            if case .fail = reading { exit(1) }
            exit(0)
        }
        if args.contains("--print") {
            switch fetchUsage() {
            case .ok(let limits):
                for l in limits { print("  " + describe(l)) }
                exit(0)
            case .fail(let text, _):
                print("  " + text)
                exit(1)
            }
        }
        let app = NSApplication.shared
        let delegate = AppDelegate()
        app.delegate = delegate
        app.setActivationPolicy(.accessory)
        withExtendedLifetime(delegate) { app.run() }
    }
}
