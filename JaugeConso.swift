import AppKit
import Combine
import ServiceManagement
import SwiftUI
import UserNotifications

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
var staleAfter: TimeInterval { Double(max(15, 3 * refreshMinutes)) * 60 }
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

// MARK: - Interface

final class Model: ObservableObject {
    @Published var limits: [Limit] = []
    @Published var updated: Date?
    @Published var message: String? = tr("Lecture de ta consommation…", "Reading your usage…")
    @Published var busy = false
    @Published var now = Date()
    @Published var problem: Problem?
    /// nil tant qu'on ne sait pas.
    @Published var notificationsOK: Bool?
    /// Relevés de la semaine (tous modèles) : [date, pourcentage], pour la courbe du widget.
    @Published var history: [[Double]] = []

    /// Une fenêtre dont l'heure de remise à zéro est passée repart de 0.
    var current: [Limit] {
        limits.map { limit in
            var l = limit
            if let r = l.reset, r <= now { l.pct = 0; l.reset = nil }
            return l
        }
    }
}

final class NotificationPresenter: NSObject, UNUserNotificationCenterDelegate {
    /// Appelé avec l'identifiant de la notification sur laquelle on a cliqué.
    var onOpen: ((String) -> Void)?

    func userNotificationCenter(_ center: UNUserNotificationCenter, didReceive response: UNNotificationResponse,
                                withCompletionHandler completionHandler: @escaping () -> Void) {
        let id = response.notification.request.identifier
        DispatchQueue.main.async { [weak self] in self?.onOpen?(id) }
        completionHandler()
    }

    func userNotificationCenter(_ center: UNUserNotificationCenter, willPresent notification: UNNotification,
                                withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void) {
        completionHandler([.banner, .sound])
    }
}

// MARK: - App

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate, NSMenuDelegate, NSWindowDelegate {
    private let model = Model()
    private let presenter = NotificationPresenter()
    private let store = UserDefaults.standard
    private var status: NSStatusItem!
    private var panel: NSPanel!
    private var host: HostView!
    private var settings: NSWindow?
    private let hotKey = HotKey()
    private var timer: Timer?
    private var timerMinutes = 0
    private var checkedUpdates = true
    private var loginApplied = true
    private var applyPending = false
    private var updating = false
    private let menu = NSMenu()
    private var popover: NSPopover?
    private var asleep = false
    private var accountChecked: Date?
    private var updateTimer: Timer?
    private var trackedDir = ""
    private var welcome: NSWindow?
    private var snapWork: DispatchWorkItem?
    private var loginWatch: Timer?

    func applicationDidFinishLaunching(_ notification: Notification) {
        store.register(defaults: ["floating": true, "alerts": true, "visible": true,
                                  "login": true, "checkUpdates": true, "iconStyle": "jauges",
                                  "look": "verre", "accent": "bleu", "compact": false, "showChart": true, "opacity": 1.0,
                                  "widgetSession": true, "widgetWeek": true, "widgetModel": true,
                                  "menuSession": true, "menuWeek": true, "alertLow": 80, "alertHigh": 95,
                                  "refreshMinutes": 5, "hotkey": true, "resetAlerts": true, "popover": false,
                                  "quiet": false, "quietFrom": 22, "quietTo": 8, "showBudget": true, "colorIcon": false])
        loadAccount()

        status = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        status.button?.image = NSImage(systemSymbolName: "gauge", accessibilityDescription: tr("Jauge de conso", "Usage gauge"))
        status.button?.target = self
        status.button?.action = #selector(statusClicked)
        status.button?.sendAction(on: [.leftMouseUp, .rightMouseUp])
        menu.delegate = self

        host = HostView(rootView: CardView(model: model,
                                           refresh: { [weak self] in self?.refresh() },
                                           hide: { [weak self] in self?.toggleWidget() },
                                           fix: { [weak self] p in self?.solve(p) }))
        panel = NSPanel(contentRect: NSRect(x: 0, y: 0, width: 300, height: 300),
                        styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        panel.contentView = host
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = true
        panel.hidesOnDeactivate = false
        panel.isMovableByWindowBackground = true
        panel.isReleasedWhenClosed = false
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        applyLevel()
        fit()
        if !panel.setFrameUsingName("widget"), let area = NSScreen.main?.visibleFrame {
            panel.setFrameTopLeftPoint(NSPoint(x: area.maxX - 316, y: area.maxY - 16))
        }
        panel.setFrameAutosaveName("widget")
        panel.delegate = self
        rescueWidget()
        NotificationCenter.default.addObserver(self, selector: #selector(rescueWidget),
                                               name: NSApplication.didChangeScreenParametersNotification, object: nil)
        if store.bool(forKey: "visible") { panel.orderFrontRegardless() }

        let center = UNUserNotificationCenter.current()
        center.delegate = presenter
        presenter.onOpen = { [weak self] id in self?.notificationClicked(id) }
        center.requestAuthorization(options: [.alert, .sound]) { [weak self] _, _ in
            if let model = self?.model { checkNotifications(model) }
        }

        // À chaque nouvelle version, l'app a été remplacée : on réinscrit l'ouverture au démarrage.
        if store.string(forKey: "lastRunVersion") != appVersion {
            store.set(appVersion, forKey: "lastRunVersion")
            if store.bool(forKey: "login") { try? SMAppService.mainApp.register() }
        }

        HotKey.action = { DispatchQueue.main.async { [weak self] in self?.toggleWidget() } }
        checkedUpdates = store.bool(forKey: "checkUpdates")
        loginApplied = store.bool(forKey: "login")
        applySettings()
        NotificationCenter.default.addObserver(self, selector: #selector(settingsChanged),
                                               name: UserDefaults.didChangeNotification, object: store)
        refresh()
        updateTimer = Timer.scheduledTimer(timeInterval: 30, target: self, selector: #selector(update), userInfo: nil, repeats: true)
        updateTimer?.tolerance = 5
        // Utilisé par la CI pour vérifier que l'app sait se remplacer elle-même.
        if CommandLine.arguments.contains("--relaunch") { try? relaunch() }
        watchSleep()
        // Premier lancement : la fenêtre d'accueil. Une installation qui a déjà des relevés n'en a pas besoin.
        if !store.bool(forKey: "welcomed") {
            if model.updated != nil { store.set(true, forKey: "welcomed") } else { showWelcome() }
        }
        // Signal anonyme : demandé une fois, quelques secondes après le lancement, à qui a déjà passé l'accueil.
        if store.bool(forKey: "welcomed") {
            DispatchQueue.main.asyncAfter(deadline: .now() + 8) { askForSignal() }
        }
    }

    /// Les réglages changent souvent par rafales (curseur d'opacité) : on les applique une fois par tour de boucle.
    @objc private func settingsChanged() {
        guard !applyPending else { return }
        applyPending = true
        DispatchQueue.main.async { [weak self] in
            self?.applyPending = false
            self?.applySettings()
        }
    }

    private func applySettings() {
        if claudeConfigDir != trackedDir {
            loadAccount()
            refresh()
        }
        if refreshMinutes != timerMinutes {
            timerMinutes = refreshMinutes
            timer?.invalidate()
            timer = Timer.scheduledTimer(timeInterval: Double(timerMinutes * 60), target: self,
                                         selector: #selector(tick), userInfo: nil, repeats: true)
            // macOS peut regrouper ce réveil avec d'autres : moins de réveils du processeur.
            timer?.tolerance = Double(timerMinutes * 6)
        }
        if store.bool(forKey: "hotkey") { hotKey.register() } else { hotKey.unregister() }
        let policy: NSApplication.ActivationPolicy = store.bool(forKey: "dock") ? .regular : .accessory
        if NSApp.activationPolicy() != policy { NSApp.setActivationPolicy(policy) }
        let login = store.bool(forKey: "login")
        if login != loginApplied {
            loginApplied = login
            do {
                if login { try SMAppService.mainApp.register() } else { try SMAppService.mainApp.unregister() }
            } catch {
                SMAppService.openSystemSettingsLoginItems()
            }
        }
        let check = store.bool(forKey: "checkUpdates")
        if check && !checkedUpdates { checkForUpdate() }
        checkedUpdates = check
        applyLevel()
        panel.alphaValue = CGFloat(min(1, max(0.3, store.double(forKey: "opacity"))))
        status.menu = store.bool(forKey: "popover") ? nil : menu
        if !store.bool(forKey: "popover") { popover?.performClose(nil) }
        update()
    }

    /// Rouvrir l'app depuis Spotlight, le Finder ou le Dock réaffiche le widget, et le ramène devant s'il est caché.
    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        if panel.isVisible { panel.orderFrontRegardless() } else { toggleWidget() }
        return true
    }

    /// Avec ⌘Tab (option « Dock ») : passer sur la jauge ramène le widget devant les autres fenêtres.
    func applicationDidBecomeActive(_ notification: Notification) {
        if store.bool(forKey: "dock"), panel.isVisible { panel.orderFrontRegardless() }
    }

    @objc private func refresh() {
        checkForUpdate()
        sendDailySignal()
        guard !model.busy else { return }
        model.busy = true
        // Le compte change rarement : une lecture par heure suffit.
        let readAccount = store.string(forKey: scopedKey("account")) == nil || accountChecked.map { -$0.timeIntervalSinceNow > 3600 } ?? true
        if readAccount { accountChecked = Date() }
        DispatchQueue.global(qos: .utility).async { [weak self] in
            let reading = fetchUsage()
            let account = readAccount ? fetchAccount() : nil
            DispatchQueue.main.async { [weak self] in self?.apply(reading, account: account, readAccount: readAccount) }
        }
    }

    private func notify(_ id: String, _ title: String, _ body: String) {
        let content = UNMutableNotificationContent()
        content.title = title
        content.body = body
        content.sound = .default
        UNUserNotificationCenter.current().add(UNNotificationRequest(identifier: id, content: content, trigger: nil))
    }

    private func apply(_ reading: Reading, account: String?, readAccount: Bool) {
        model.busy = false
        if readAccount { store.set(account, forKey: scopedKey("account")) }
        switch reading {
        case .ok(let limits):
            archive(limits)
            model.limits = limits
            model.updated = Date()
            model.message = nil
            model.problem = nil
            store.set(try? JSONEncoder().encode(limits), forKey: scopedKey("limits"))
            store.set(model.updated, forKey: scopedKey("updated"))
            record(limits)
            alert(limits)
        case .fail(let text, let problem):
            model.message = text
            model.problem = problem
        }
        update()
    }

    /// Garde un relevé par quart d'heure (ou à chaque changement) de la semaine, sur 8 jours, pour la courbe.
    private func record(_ limits: [Limit]) {
        guard let week = limits.first(where: { $0.kind == "week" }) else { return }
        let now = Date().timeIntervalSince1970
        var history = model.history.filter { $0.count == 2 && $0[0] > now - 8 * 86400 }
        if let last = history.last, last[1] == week.pct, now - last[0] < 900 { return }
        history.append([now, week.pct])
        model.history = history
        store.set(history, forKey: scopedKey("history"))
    }

    private var quietNow: Bool {
        store.bool(forKey: "quiet") && isQuiet(Date(), from: store.integer(forKey: "quietFrom"), to: store.integer(forKey: "quietTo"))
    }

    private func alert(_ limits: [Limit]) {
        // Pendant les heures calmes, rien n'est marqué comme envoyé : l'alerte partira à la fin de la pause.
        guard store.bool(forKey: "alerts"), !quietNow else { return }
        var sent = store.dictionary(forKey: "sent") as? [String: Int] ?? [:]
        let today = Date().timeIntervalSince1970 / 3600
        sent = sent.filter { (Double($0.key.components(separatedBy: "|").last ?? "") ?? 0) > today - 24 }
        for l in limits {
            let step = alertStep(l.pct, low: store.integer(forKey: "alertLow"), high: store.integer(forKey: "alertHigh"))
            let key = l.id + "|" + String(Int((((l.reset ?? Date()).timeIntervalSince1970) / 3600).rounded()))
            if step > (sent[key] ?? 0) {
                sent[key] = step
                notify(key, l.name + tr(" : ", ": ") + percent(l.pct) + tr(" utilisés", " used"),
                       l.reset.map { tr("Remise à zéro ", "Resets ") + day($0) } ?? "")
            } else if let hit = hitSoon(l, now: Date()), sent["pace " + key] == nil {
                sent["pace " + key] = 1
                let delay = remaining(hit.timeIntervalSinceNow)
                notify("pace " + key, l.name + tr(" : limite dans \(delay) à ce rythme", ": limit in \(delay) at this pace"),
                       percent(l.pct) + tr(" utilisés. Limite vers ", " used. Limit around ") + (l.isWeek ? day(hit) : hour(hit)))
            }
        }
        store.set(sent, forKey: "sent")
    }

    @objc private func update() {
        model.now = Date()
        let limits = model.current
        var items: [(label: String, pct: Double)] = []
        if store.bool(forKey: "menuSession"), let s = limits.first(where: { $0.isSession }) { items.append((label: "5h", pct: s.pct)) }
        if store.bool(forKey: "menuWeek"), let w = limits.filter({ $0.isWeek }).map({ $0.pct }).max() {
            items.append((label: tr("7j", "7d"), pct: w))
        }
        let style = store.string(forKey: "iconStyle")
        let low = store.integer(forKey: "alertLow"), high = store.integer(forKey: "alertHigh")
        // Couleur choisie pour l'icône ; les couleurs d'alerte passent devant.
        let base = menuColor(store.string(forKey: "menuColor") ?? "auto", custom: store.string(forKey: "menuColorHex") ?? "")
        let progress = store.string(forKey: "menuColor") == "progression"
        let colors = items.map { item -> NSColor? in
            (store.bool(forKey: "colorIcon") ? alertColor(item.pct, low: low, high: high) : nil) ?? (progress ? progressColor(item.pct) : base)
        }
        status.button?.title = ""
        if items.isEmpty {
            status.button?.image = NSImage(systemSymbolName: "gauge", accessibilityDescription: tr("Jauge de conso", "Usage gauge"))
        } else if style == "texte" {
            status.button?.image = nil
            let font = NSFont.monospacedDigitSystemFont(ofSize: NSFont.menuBarFont(ofSize: 0).pointSize, weight: .regular)
            let title = NSMutableAttributedString()
            for (i, item) in items.enumerated() {
                var attributes: [NSAttributedString.Key: Any] = [.font: font]
                if let color = colors[i] { attributes[.foregroundColor] = color }
                title.append(NSAttributedString(string: (i > 0 ? "  " : "") + item.label + " " + percent(item.pct), attributes: attributes))
            }
            status.button?.attributedTitle = title
        } else {
            let rings = style == "anneaux"
            let image = rings ? menuBarRings(items) : menuBarImage(items)
            status.button?.image = colors.contains { $0 != nil } ? coloredIcon(image, slot: rings ? ringSlot : gaugeSlot, colors: colors) : image
        }
        var summary = items.map { $0.label + tr(" : ", ": ") + percent($0.pct) }.joined(separator: ", ")
        let stale = isStale(model.updated, now: model.now)
        status.button?.appearsDisabled = stale
        if stale, let updated = model.updated { summary += tr(" (ancien relevé : ", " (old reading: ") + day(updated) + ")" }
        status.button?.toolTip = tr("Consommation Claude ", "Claude usage ") + summary
        status.button?.setAccessibilityLabel(tr("Consommation Claude ", "Claude usage ") + summary)
        checkResets()
        DispatchQueue.main.async { [weak self] in self?.fit() }
    }

    /// Le menu n'est construit qu'au moment où il s'ouvre.
    func menuNeedsUpdate(_ menu: NSMenu) {
        menu.removeAllItems()
        fill(menu, model.current)
    }

    private func fill(_ menu: NSMenu, _ limits: [Limit]) {
        func add(_ title: String, _ action: Selector?, on: Bool? = nil, key: String = "") {
            let item = NSMenuItem(title: title, action: action, keyEquivalent: key)
            if action != nil { item.target = self }
            if let on = on { item.state = on ? .on : .off }
            menu.addItem(item)
        }
        let account = store.string(forKey: scopedKey("account"))
        if let account = account { add(tr("Compte : ", "Account: ") + account, nil) }
        let dirs = knownConfigDirs()
        if dirs.count > 1 {
            let accounts = NSMenu()
            for dir in dirs {
                let item = NSMenuItem(title: accountName(dir), action: #selector(setAccount(_:)), keyEquivalent: "")
                item.target = self
                item.representedObject = dir
                item.state = dir == claudeConfigDir ? .on : .off
                accounts.addItem(item)
            }
            let item = NSMenuItem(title: tr("Changer de compte", "Switch account"), action: nil, keyEquivalent: "")
            item.submenu = accounts
            menu.addItem(item)
        }
        for l in limits {
            add(describe(l), nil)
        }
        if !limits.isEmpty || account != nil { menu.addItem(.separator()) }
        add(panel.isVisible ? tr("Masquer le widget", "Hide widget") : tr("Afficher le widget", "Show widget"), #selector(toggleWidget))
        if store.bool(forKey: "hotkey"), let item = menu.items.last {
            item.keyEquivalent = "j"
            item.keyEquivalentModifierMask = [.command, .option]
        }
        add(tr("Réglages…", "Settings…"), #selector(openSettings), key: ",")
        if model.problem != nil { add(tr("Vérifier l'installation…", "Check setup…"), #selector(showWelcome)) }
        menu.addItem(.separator())
        if updating {
            add(tr("Mise à jour en cours…", "Updating…"), nil)
        } else if let version = availableVersion {
            let title = tr("Version \(version) disponible…", "Version \(version) available…")
            add(title, #selector(showUpdate))
            let bold = NSFont.boldSystemFont(ofSize: NSFont.menuFont(ofSize: 0).pointSize)
            menu.items.last?.attributedTitle = NSAttributedString(string: title, attributes: [.font: bold])
        }
        if updating || availableVersion != nil { menu.addItem(.separator()) }
        add(tr("Actualiser", "Refresh"), #selector(refresh), key: "r")
        add(tr("Ouvrir la page Usage", "Open the Usage page"), #selector(openUsage))
        add(tr("Quitter", "Quit"), #selector(quit), key: "q")
        menu.addItem(.separator())
        add("Jauge Conso " + appVersion, nil)
    }

    /// Ajuste la hauteur au contenu en gardant le coin supérieur droit en place.
    private func fit() {
        host.layoutSubtreeIfNeeded()
        let size = host.fittingSize
        guard size.height > 0, size != panel.frame.size else { return }
        let f = panel.frame
        panel.setFrame(NSRect(x: f.maxX - size.width, y: f.maxY - size.height, width: size.width, height: size.height), display: true)
        panel.invalidateShadow()
    }

    private func applyLevel() { panel.level = store.bool(forKey: "floating") ? .floating : .normal }

    @objc private func toggleWidget() {
        // Caché derrière une fenêtre, le widget revient devant au lieu de disparaître.
        if panel.isVisible && !isCovered(panel) { panel.orderOut(nil) } else { panel.orderFrontRegardless() }
        store.set(panel.isVisible, forKey: "visible")
        update()
    }
    @objc private func openSettings() {
        // La case reflète l'état réel : il a pu changer dans les Réglages Système.
        loginApplied = SMAppService.mainApp.status == .enabled
        store.set(loginApplied, forKey: "login")
        if settings == nil {
            let window = NSWindow(contentViewController: settingsTabs { [weak self] in self?.showWelcome() })
            window.styleMask = [.titled, .closable]
            window.toolbarStyle = .preference
            window.isReleasedWhenClosed = false
            window.center()
            settings = window
        }
        NSApp.activate(ignoringOtherApps: true)
        settings?.makeKeyAndOrderFront(nil)
    }
    @objc private func openUsage() {
        if let url = URL(string: "https://claude.ai/settings/usage") { NSWorkspace.shared.open(url) }
    }
    @objc private func quit() { NSApp.terminate(nil) }
}

// MARK: - Veille, popover, remises à zéro, semaines passées

extension AppDelegate {
    /// Charge les derniers relevés du compte suivi : au démarrage, puis à chaque changement de compte.
    fileprivate func loadAccount() {
        trackedDir = claudeConfigDir
        accountChecked = nil
        model.limits = []
        model.updated = nil
        model.message = tr("Lecture de ta consommation…", "Reading your usage…")
        if let data = store.data(forKey: scopedKey("limits")), let saved = try? JSONDecoder().decode([Limit].self, from: data) {
            model.limits = saved
            model.updated = store.object(forKey: scopedKey("updated")) as? Date
            model.message = nil
            model.problem = nil
        }
        model.history = store.array(forKey: scopedKey("history")) as? [[Double]] ?? []
    }

    @objc fileprivate func setAccount(_ sender: NSMenuItem) {
        store.set(sender.representedObject as? String ?? "", forKey: "claudeDir")
    }

    /// Liens jauge-conso://refresh, show, hide, toggle et settings, pour l'app Raccourcis ou un script.
    func application(_ application: NSApplication, open urls: [URL]) {
        for url in urls where url.scheme == "jauge-conso" {
            switch url.host ?? "" {
            case "refresh": refresh()
            case "show": if !panel.isVisible { toggleWidget() }
            case "hide": if panel.isVisible { toggleWidget() }
            case "toggle": toggleWidget()
            case "settings": openSettings()
            default: break
            }
        }
    }

    /// Lecture programmée : rien pendant que l'écran est verrouillé ou éteint, personne ne regarde.
    @objc fileprivate func tick() {
        if !asleep { refresh() }
    }

    fileprivate func watchSleep() {
        let workspace = NSWorkspace.shared.notificationCenter
        workspace.addObserver(self, selector: #selector(sleeping), name: NSWorkspace.screensDidSleepNotification, object: nil)
        workspace.addObserver(self, selector: #selector(awake), name: NSWorkspace.screensDidWakeNotification, object: nil)
        workspace.addObserver(self, selector: #selector(awake), name: NSWorkspace.didWakeNotification, object: nil)
        let screen = DistributedNotificationCenter.default()
        screen.addObserver(self, selector: #selector(sleeping), name: Notification.Name("com.apple.screenIsLocked"), object: nil)
        screen.addObserver(self, selector: #selector(awake), name: Notification.Name("com.apple.screenIsUnlocked"), object: nil)
    }

    @objc private func sleeping() { asleep = true }

    @objc private func awake() {
        let wasAsleep = asleep
        asleep = false
        if wasAsleep || isStale(model.updated, now: Date()) { refresh() }
    }

    /// En mode popover, un clic ouvre le widget sous l'icône ; clic droit ou Ctrl-clic ouvre le menu.
    @objc fileprivate func statusClicked() {
        guard let button = status.button else { return }
        let event = NSApp.currentEvent
        if event?.type == .rightMouseUp || event?.modifierFlags.contains(.control) == true {
            status.menu = menu
            button.performClick(nil)
            status.menu = nil
            return
        }
        if popover?.isShown == true { popover?.performClose(nil) } else { showPopover() }
    }

    fileprivate func showPopover() {
        guard let button = status.button else { return }
        if popover == nil {
            let card = CardView(model: model, refresh: { [weak self] in self?.refresh() },
                                hide: { [weak self] in self?.popover?.performClose(nil) },
                                fix: { [weak self] p in self?.solve(p) }, bare: true)
            let hosting = NSHostingController(rootView: card)
            hosting.sizingOptions = [.preferredContentSize]
            let pop = NSPopover()
            pop.contentViewController = hosting
            pop.behavior = .transient
            popover = pop
        }
        popover?.show(relativeTo: button.bounds, of: button, preferredEdge: .minY)
        popover?.contentViewController?.view.window?.makeKey()
    }

    /// Une alerte cliquée montre le widget ; une notification de mise à jour ouvre la fenêtre de mise à jour.
    fileprivate func notificationClicked(_ id: String) {
        if id.hasPrefix("update-") { showUpdate(); return }
        if store.bool(forKey: "popover") {
            showPopover()
        } else if panel.isVisible {
            panel.orderFrontRegardless()
        } else {
            toggleWidget()
        }
    }

    /// Règle un problème, puis relit la conso toutes les 15 secondes pendant 3 minutes, le temps de se connecter.
    fileprivate func solve(_ p: Problem) {
        fix(p)
        loginWatch?.invalidate()
        var tries = 0
        loginWatch = Timer.scheduledTimer(withTimeInterval: 15, repeats: true) { [weak self] timer in
            DispatchQueue.main.async {
                tries += 1
                guard let self = self, self.model.problem != nil, tries <= 12 else { timer.invalidate(); return }
                self.refresh()
            }
        }
    }

    @objc fileprivate func showWelcome() {
        if welcome == nil {
            let view = WelcomeView(model: model,
                                   recheck: { [weak self] in
                                       guard let self = self else { return }
                                       checkNotifications(self.model)
                                       self.refresh()
                                   },
                                   done: { [weak self] in
                                       guard let self = self else { return }
                                       self.store.set(true, forKey: "welcomed")
                                       if signalAvailable {
                                           setSignal(self.store.bool(forKey: "signal"), store: self.store)
                                           sendDailySignal(store: self.store)
                                       }
                                       self.welcome?.close()
                                   })
            let window = NSWindow(contentViewController: NSHostingController(rootView: view))
            window.title = "Jauge Conso"
            window.styleMask = [.titled, .closable]
            window.isReleasedWhenClosed = false
            window.center()
            welcome = window
        }
        checkNotifications(model)
        NSApp.activate(ignoringOtherApps: true)
        welcome?.makeKeyAndOrderFront(nil)
    }

    /// Ramène le widget sur un écran s'il n'en reste presque rien de visible, par exemple après avoir débranché un écran.
    @objc fileprivate func rescueWidget() {
        let areas = NSScreen.screens.map { $0.visibleFrame }
        guard screenArea(for: panel.frame, among: areas) == nil, let main = NSScreen.main?.visibleFrame else { return }
        panel.setFrameTopLeftPoint(NSPoint(x: main.maxX - panel.frame.width - 16, y: main.maxY - 16))
    }

    /// Aimante le widget aux bords quand on le lâche près d'eux.
    func windowDidMove(_ notification: Notification) {
        guard (notification.object as? NSWindow) === panel else { return }
        snapWork?.cancel()
        let work = DispatchWorkItem { [weak self] in self?.snapWidget() }
        snapWork = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.25, execute: work)
    }

    private func snapWidget() {
        // Encore en train de glisser : on attend qu'il soit lâché.
        if NSEvent.pressedMouseButtons != 0 {
            windowDidMove(Notification(name: NSWindow.didMoveNotification, object: panel))
            return
        }
        guard let area = screenArea(for: panel.frame, among: NSScreen.screens.map { $0.visibleFrame }) else { return rescueWidget() }
        let target = snapped(panel.frame, in: area)
        if target.origin != panel.frame.origin { panel.setFrame(target, display: true, animate: true) }
    }

    /// Prévient quand une limite qui avait déclenché une alerte repart de zéro, dans la demi-heure qui suit.
    fileprivate func checkResets() {
        guard store.bool(forKey: "alerts"), store.bool(forKey: "resetAlerts") else { return }
        let now = Date(), low = Double(store.integer(forKey: "alertLow"))
        var sent = store.dictionary(forKey: "sent") as? [String: Int] ?? [:]
        var changed = false
        for l in model.limits {
            guard let reset = l.reset, reset <= now, now.timeIntervalSince(reset) < 1800, l.pct >= low else { continue }
            let key = "reset " + l.id + "|" + String(Int((reset.timeIntervalSince1970 / 3600).rounded()))
            guard sent[key] == nil else { continue }
            sent[key] = 1
            changed = true
            if !quietNow {
                notify(key, l.name + tr(" : de nouveau à 0 %", ": back to 0%"),
                       tr("Tu peux reprendre. La fenêtre précédente avait atteint ", "You can pick up again. The previous window reached ") + percent(l.pct) + ".")
            }
        }
        if changed { store.set(sent, forKey: "sent") }
    }

    /// Garde la conso finale de chaque semaine terminée (6 mois), pour les Réglages.
    fileprivate func archive(_ limits: [Limit]) {
        guard let week = finishedWeek(old: model.limits.first { $0.kind == "week" }, new: limits.first { $0.kind == "week" },
                                      history: model.history, now: Date()) else { return }
        var weeks = store.array(forKey: scopedKey("weeks")) as? [[Double]] ?? []
        if let last = weeks.last, last.count == 2, abs(last[0] - week[0]) < 86400 { return }
        weeks.append(week)
        store.set(Array(weeks.suffix(26)), forKey: scopedKey("weeks"))
    }
}

// MARK: - Mises à jour de l'app

extension AppDelegate {
    /// Au plus une vérification par jour.
    private func checkForUpdate() {
        guard store.bool(forKey: "checkUpdates") else { return }
        if let last = store.object(forKey: "lastUpdateCheck") as? Date,
           abs(Date().timeIntervalSince(last)) < 86400 { return }
        store.set(Date(), forKey: "lastUpdateCheck")
        fetchLatestVersion { [weak self] version in
            DispatchQueue.main.async { [weak self] in self?.found(version) }
        }
    }

    private func found(_ version: String?) {
        guard let version = version else { return }
        store.set(version, forKey: "latestVersion")
        if isNewer(version, than: appVersion), store.string(forKey: "notifiedVersion") != version {
            store.set(version, forKey: "notifiedVersion")
            notify("update-" + version, tr("Jauge Conso \(version) est disponible", "Jauge Conso \(version) is available"),
                   tr("Ouvre le menu de la jauge pour l'installer.", "Open the gauge menu to install it."))
        }
        update()
    }

    private var availableVersion: String? {
        guard store.bool(forKey: "checkUpdates"), let v = store.string(forKey: "latestVersion"),
              isNewer(v, than: appVersion) else { return nil }
        return v
    }

    @objc private func showUpdate() {
        guard let version = availableVersion else { return }
        let box = NSAlert()
        box.messageText = tr("Jauge Conso \(version) est disponible", "Jauge Conso \(version) is available")
        box.informativeText = tr("Tu utilises la version \(appVersion). Homebrew installe la nouvelle en une minute environ, puis l'app se rouvre.",
                                 "You have version \(appVersion). Homebrew installs the new one in about a minute, then the app reopens.")
        box.addButton(withTitle: tr("Mettre à jour", "Update"))
        box.addButton(withTitle: tr("Voir les nouveautés", "See what's new"))
        box.addButton(withTitle: tr("Plus tard", "Later"))
        NSApp.activate(ignoringOtherApps: true)
        switch box.runModal() {
        case .alertFirstButtonReturn:
            startUpdate()
        case .alertSecondButtonReturn:
            if let url = URL(string: "https://github.com/\(repository)/releases/tag/v\(version)") { NSWorkspace.shared.open(url) }
        default:
            break
        }
    }
    private func startUpdate() {
        guard !updating else { return }
        updating = true
        update()
        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            var problem = installUpdate()
            if problem == nil {
                do { try relaunch() } catch { problem = error.localizedDescription }
            }
            let result = problem
            DispatchQueue.main.async { [weak self] in
                if let result = result { self?.updateFailed(result) }
            }
        }
    }
    private func updateFailed(_ detail: String) {
        updating = false
        update()
        let box = NSAlert()
        box.alertStyle = .warning
        box.messageText = tr("La mise à jour n'a pas marché", "The update didn't work")
        box.informativeText = tr("Essaie dans le Terminal avec cette commande :", "Try in Terminal with this command:")
            + "\n\n" + updateCommand + "\n\n" + detail
        box.addButton(withTitle: tr("Copier la commande", "Copy command"))
        box.addButton(withTitle: tr("Fermer", "Close"))
        NSApp.activate(ignoringOtherApps: true)
        if box.runModal() == .alertFirstButtonReturn {
            NSPasteboard.general.clearContents()
            NSPasteboard.general.setString(updateCommand, forType: .string)
        }
    }
}
