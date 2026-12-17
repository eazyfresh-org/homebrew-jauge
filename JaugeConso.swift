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
}

struct Pace {
    var elapsed: Double?
    var text: String?
    var risk = false
    var hit: Date? // moment où la limite serait atteinte
}

/// Au-delà, les chiffres affichés ne sont plus fiables : l'app les relit normalement toutes les 5 minutes.
let staleAfter: TimeInterval = 15 * 60
func isStale(_ updated: Date?, now: Date) -> Bool {
    updated.map { now.timeIntervalSince($0) > staleAfter } ?? true
}

enum Reading {
    case ok([Limit])
    case fail(String)
}

/// Français si c'est la langue préférée du Mac, anglais sinon.
var french = Locale.preferredLanguages.first?.hasPrefix("fr") ?? false
func tr(_ fr: String, _ en: String) -> String { french ? fr : en }

func localDate(_ date: Date, _ template: String) -> String {
    let f = DateFormatter()
    // En anglais, la langue est forcée mais la région du Mac garde son format d'heure (12 h ou 24 h).
    f.locale = Locale(identifier: french ? "fr_FR" : "en_" + (Locale.current.region?.identifier ?? "US"))
    f.setLocalizedDateFormatFromTemplate(template)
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

// MARK: - Lecture via Claude Code

// Commandes locales : aucun appel de modèle, et l'app ne lit jamais le jeton de connexion.
let findClaude = #"""
C=""
for p in "$HOME/.local/bin/claude" /opt/homebrew/bin/claude /usr/local/bin/claude "$HOME/.claude/local/claude"; do
  [ -x "$p" ] && C="$p" && break
done
[ -z "$C" ] && C=$(/bin/zsh -lic 'whence -p claude' </dev/null 2>/dev/null | tail -n 1)
[ -x "$C" ] || { echo NOCLI; exit 0; }
export PATH="$(dirname "$C"):/opt/homebrew/bin:/usr/local/bin:$PATH"
cd "${TMPDIR:-/tmp}"

"""#
let accountCommand = findClaude + #"exec "$C" auth status"#
let usageCommand = findClaude + #"""
exec "$C" -p "/usage" --output-format json --no-session-persistence --setting-sources user --strict-mcp-config --settings '{"disableAllHooks":true}'
"""#

/// Lance une commande et rend sa sortie. Au-delà du délai, elle est arrêtée.
func run(_ command: String, timeout seconds: Double) throws -> String {
    let process = Process()
    process.executableURL = URL(fileURLWithPath: "/bin/sh")
    process.arguments = ["-c", command]
    let pipe = Pipe()
    process.standardOutput = pipe
    process.standardError = pipe
    process.standardInput = FileHandle.nullDevice
    try process.run()
    let timeout = DispatchWorkItem { if process.isRunning { process.terminate() } }
    DispatchQueue.global().asyncAfter(deadline: .now() + seconds, execute: timeout)
    let data = pipe.fileHandleForReading.readDataToEndOfFile()
    process.waitUntilExit()
    timeout.cancel()
    return String(decoding: data, as: UTF8.self)
}

/// Compte connecté à Claude Code : « e-mail · organisation ». Ne sert qu'à l'affichage dans le menu.
func parseAccount(_ output: String) -> String? {
    guard let start = output.firstIndex(of: "{"), let end = output.lastIndex(of: "}"), start < end,
          let json = try? JSONSerialization.jsonObject(with: Data(output[start...end].utf8)) as? [String: Any],
          json["loggedIn"] as? Bool == true else { return nil }
    let email = (json["email"] as? String).flatMap { $0.isEmpty ? nil : $0 }
    var organization = (json["orgName"] as? String).flatMap { $0.isEmpty ? nil : $0 }
    // L'organisation d'un compte personnel répète l'e-mail : inutile de l'afficher.
    if let e = email, let o = organization, o.contains(e) { organization = nil }
    let parts = [email, organization].compactMap { $0 }
    return parts.isEmpty ? nil : parts.joined(separator: " · ")
}

func fetchAccount() -> String? {
    (try? run(accountCommand, timeout: 20)).flatMap(parseAccount)
}

func fetchUsage() -> Reading {
    let output: String
    do { output = try run(usageCommand, timeout: 60) } catch {
        return .fail(tr("Lecture impossible : ", "Can't read usage: ") + error.localizedDescription)
    }
    if output.hasPrefix("NOCLI") {
        return .fail(tr("Claude Code est introuvable sur ce Mac. Installe-le, connecte-toi avec /login, puis actualise.",
                        "Claude Code isn't on this Mac. Install it, sign in with /login, then refresh."))
    }
    var text = output
    for line in output.components(separatedBy: "\n") where line.hasPrefix("{") {
        if let json = try? JSONSerialization.jsonObject(with: Data(line.utf8)) as? [String: Any],
           let result = json["result"] as? String { text = result }
    }
    let limits = parseUsage(text, now: Date())
    if !limits.isEmpty { return .ok(limits) }
    if text.contains("Estimated cost") {
        return .fail(tr("Claude Code ne renvoie pas de limites. Vérifie dans un terminal que /login utilise ton abonnement et que /usage affiche des barres.",
                        "Claude Code returned no limits. In a terminal, check that /login uses your subscription and that /usage shows bars."))
    }
    let detail = text.trimmingCharacters(in: .whitespacesAndNewlines)
    return .fail(tr("Lecture impossible : ", "Can't read usage: ") + (detail.isEmpty ? tr("aucune réponse de Claude Code", "no answer from Claude Code") : String(detail.prefix(160))))
}

// MARK: - Mises à jour

let repository = "eazyfresh-org/homebrew-jauge"
let updateCommand = "brew update && brew install eazyfresh-org/jauge/jauge-conso && jauge-conso"

var appVersion: String {
    Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "0"
}

/// "v1.10.0" est plus récent que "1.9". Tout ce qui n'est pas une version simple est refusé.
func cleanVersion(_ tag: String) -> String? {
    guard let g = groups(#"^v?(\d{1,4}(?:\.\d{1,4}){0,2})$"#, tag) else { return nil }
    return g[1]
}
func isNewer(_ candidate: String, than current: String) -> Bool {
    func parts(_ v: String) -> [Int] {
        let p = v.components(separatedBy: ".").map { Int($0) ?? 0 }
        return p + Array(repeating: 0, count: max(0, 3 - p.count))
    }
    return parts(current).lexicographicallyPrecedes(parts(candidate))
}

/// Lit la dernière version publiée sur GitHub. Aucune donnée de consommation n'est envoyée.
func fetchLatestVersion(_ completion: @escaping @Sendable (String?) -> Void) {
    guard let url = URL(string: "https://api.github.com/repos/\(repository)/releases/latest") else { return completion(nil) }
    var request = URLRequest(url: url, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 20)
    request.setValue("application/vnd.github+json", forHTTPHeaderField: "Accept")
    URLSession.shared.dataTask(with: request) { data, response, _ in
        guard (response as? HTTPURLResponse)?.statusCode == 200, let data = data,
              let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let tag = json["tag_name"] as? String else { return completion(nil) }
        completion(cleanVersion(tag))
    }.resume()
}

/// Installe la dernière version avec Homebrew. Rend nil si elle est prête, sinon la fin de la sortie.
func installUpdate() -> String? {
    let script = brewPath + #"""
    "$BREW" update && "$BREW" install eazyfresh-org/jauge/jauge-conso && echo "INSTALLED $(jauge-conso --version)"
    """#
    let output: String
    do { output = try run(script, timeout: 900) } catch { return error.localizedDescription }
    let installed = output.components(separatedBy: "\n").last { $0.hasPrefix("INSTALLED ") }?.dropFirst(10)
    if let version = installed.flatMap({ cleanVersion(String($0)) }), isNewer(version, than: appVersion) { return nil }
    return String(output.trimmingCharacters(in: .whitespacesAndNewlines).suffix(300))
}

/// Remplace l'app ouverte par celle que Homebrew a installée. La commande ferme l'app.
/// Le fork la détache : sinon elle s'arrêterait avec l'app, et pkill ignore les processus dont il descend.
func relaunch() throws {
    let process = Process()
    process.executableURL = URL(fileURLWithPath: "/bin/sh")
    process.arguments = ["-c", brewPath + "exec /usr/bin/perl -MPOSIX -e 'exit if fork; setsid(); exec @ARGV' jauge-conso"]
    process.standardInput = FileHandle.nullDevice
    process.standardOutput = FileHandle.nullDevice
    process.standardError = FileHandle.nullDevice
    try process.run()
}

private let brewPath = #"""
BREW=""
for p in /opt/homebrew/bin/brew /usr/local/bin/brew; do [ -x "$p" ] && BREW="$p" && break; done
[ -n "$BREW" ] || { echo "Homebrew: not found"; exit 1; }
export PATH="$(dirname "$BREW"):/usr/bin:/bin:/usr/sbin:/sbin" NONINTERACTIVE=1 HOMEBREW_NO_ENV_HINTS=1 HOMEBREW_NO_INSTALL_CLEANUP=1

"""#

// MARK: - Interface

final class Model: ObservableObject {
    @Published var limits: [Limit] = []
    @Published var updated: Date?
    @Published var message: String? = tr("Lecture de ta consommation…", "Reading your usage…")
    @Published var busy = false
    @Published var now = Date()

    /// Une fenêtre dont l'heure de remise à zéro est passée repart de 0.
    var current: [Limit] {
        limits.map { limit in
            var l = limit
            if let r = l.reset, r <= now { l.pct = 0; l.reset = nil }
            return l
        }
    }
}

extension Color {
    static let sea = Color(red: 0.039, green: 0.145, blue: 0.251)
    static let track = Color(red: 0.114, green: 0.255, blue: 0.388)
    static let sky = Color(red: 0.561, green: 0.827, blue: 1)
    static let hot = Color(red: 1, green: 0.361, blue: 0.541)
    static let soft = Color(red: 0.725, green: 0.804, blue: 0.878)
}

/// Barre avec le pourcentage écrit dedans. Le texte change de couleur là où la barre est remplie.
struct UsageBar: View {
    var pct: Double
    var elapsed: Double?
    var color: Color
    var height: CGFloat

    private func label(_ ink: Color) -> some View {
        Text(percent(pct))
            .font(.system(size: height * 0.58, weight: .semibold))
            .monospacedDigit()
            .foregroundColor(ink)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    var body: some View {
        VStack(spacing: 2) {
            GeometryReader { geo in
                let filled = geo.size.width * CGFloat(min(100, max(0, pct)) / 100)
                ZStack(alignment: .leading) {
                    Color.track
                    label(.white)
                    ZStack {
                        color
                        label(.sea)
                    }
                    .mask(alignment: .leading) { Rectangle().frame(width: filled) }
                }
                .clipShape(RoundedRectangle(cornerRadius: 7, style: .continuous))
            }
            .frame(height: height)
            if let e = elapsed {
                GeometryReader { geo in
                    Image(systemName: "arrowtriangle.up.fill")
                        .font(.system(size: 7))
                        .foregroundColor(.white)
                        .position(x: min(geo.size.width - 5, max(5, geo.size.width * CGFloat(e))), y: 4)
                }
                .frame(height: 8)
                .help(tr("Temps écoulé dans la fenêtre", "Time elapsed in this window"))
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(percent(pct) + tr(" utilisés", " used"))
    }
}

struct LimitView: View {
    var limit: Limit
    var now: Date
    var large: Bool

    var body: some View {
        let p = pace(limit, now: now)
        let alert = limit.pct >= 80 || p.risk
        VStack(alignment: .leading, spacing: 5) {
            HStack {
                Text(limit.name).font(.system(size: 14, weight: .medium)).foregroundColor(.white)
                Spacer()
                Text(limit.reset.map { tr("reste ", "") + remaining($0.timeIntervalSince(now)) + tr("", " left") } ?? tr("pas de fenêtre en cours", "no active window"))
                    .font(.system(size: 12)).foregroundColor(.soft)
            }
            UsageBar(pct: limit.pct, elapsed: p.elapsed, color: alert ? .hot : .sky, height: large ? 30 : 22)
            if let note = p.text {
                Text(note).font(.system(size: 12)).foregroundColor(.soft)
            }
        }
    }
}

/// Image de la barre des menus : « 5h [ 23 % ]  7j [ 41 % ] ».
/// Image « template » : macOS la colore selon le thème de la barre des menus.
func menuBarImage(_ items: [(label: String, pct: Double)]) -> NSImage {
    let pill = CGSize(width: 42, height: 15), labelWidth: CGFloat = 17, gap: CGFloat = 8
    let width = CGFloat(items.count) * (labelWidth + pill.width + gap) - gap
    let image = NSImage(size: NSSize(width: width, height: 18), flipped: false) { _ in
        guard let ctx = NSGraphicsContext.current?.cgContext else { return false }
        func line(_ text: String, _ size: CGFloat) -> CTLine {
            let font = NSFont.monospacedDigitSystemFont(ofSize: size, weight: .semibold)
            return CTLineCreateWithAttributedString(
                NSAttributedString(string: text, attributes: [.font: font, .foregroundColor: NSColor.black]))
        }
        // Calque isolé : le texte évidé ne perce que la barre, pas le fond.
        ctx.beginTransparencyLayer(auxiliaryInfo: nil)
        ctx.textMatrix = .identity
        var x: CGFloat = 0
        for item in items {
            ctx.textPosition = CGPoint(x: x, y: 5.5)
            CTLineDraw(line(item.label, 10), ctx)

            let rect = CGRect(x: x + labelWidth, y: 1.5, width: pill.width, height: pill.height)
            let filled = rect.width * CGFloat(min(100, max(0, item.pct)) / 100)
            let number = line(percent(item.pct), 10.5)
            let origin = CGPoint(x: rect.midX - CGFloat(CTLineGetTypographicBounds(number, nil, nil, nil)) / 2, y: 5.5)

            ctx.saveGState()
            ctx.addPath(CGPath(roundedRect: rect, cornerWidth: 4.5, cornerHeight: 4.5, transform: nil))
            ctx.clip()
            let full = CGRect(x: rect.minX, y: rect.minY, width: filled, height: rect.height)
            let empty = CGRect(x: rect.minX + filled, y: rect.minY, width: rect.width - filled, height: rect.height)
            ctx.saveGState()
            ctx.clip(to: empty)
            ctx.setFillColor(CGColor(gray: 0, alpha: 0.25))
            ctx.fill(empty)
            ctx.textPosition = origin
            CTLineDraw(number, ctx)
            ctx.restoreGState()
            ctx.saveGState()
            ctx.clip(to: full)
            ctx.setFillColor(CGColor(gray: 0, alpha: 1))
            ctx.fill(full)
            ctx.setBlendMode(.destinationOut)
            ctx.textPosition = origin
            CTLineDraw(number, ctx)
            ctx.restoreGState()
            ctx.restoreGState()
            x += labelWidth + pill.width + gap
        }
        ctx.endTransparencyLayer()
        return true
    }
    image.isTemplate = true
    return image
}

/// Variante « anneaux » : « 5h ◔  7j ◑ », un cercle qui se remplit par limite.
func menuBarRings(_ items: [(label: String, pct: Double)]) -> NSImage {
    let labelWidth: CGFloat = 17, ring: CGFloat = 13, gap: CGFloat = 8, lineWidth: CGFloat = 2.2
    let width = CGFloat(items.count) * (labelWidth + ring + gap) - gap
    let image = NSImage(size: NSSize(width: width, height: 18), flipped: false) { _ in
        guard let ctx = NSGraphicsContext.current?.cgContext else { return false }
        let font = NSFont.monospacedDigitSystemFont(ofSize: 10, weight: .semibold)
        ctx.textMatrix = .identity
        ctx.setLineWidth(lineWidth)
        ctx.setLineCap(.round)
        var x: CGFloat = 0
        for item in items {
            ctx.textPosition = CGPoint(x: x, y: 5.5)
            CTLineDraw(CTLineCreateWithAttributedString(
                NSAttributedString(string: item.label, attributes: [.font: font, .foregroundColor: NSColor.black])), ctx)

            let center = CGPoint(x: x + labelWidth + ring / 2, y: 9)
            let radius = (ring - lineWidth) / 2
            ctx.setStrokeColor(CGColor(gray: 0, alpha: 0.25))
            ctx.addArc(center: center, radius: radius, startAngle: 0, endAngle: 2 * .pi, clockwise: false)
            ctx.strokePath()
            let fraction = CGFloat(min(100, max(0, item.pct)) / 100)
            if fraction > 0 {
                // Part du haut et tourne dans le sens des aiguilles d'une montre.
                ctx.setStrokeColor(CGColor(gray: 0, alpha: 1))
                ctx.addArc(center: center, radius: radius, startAngle: .pi / 2,
                           endAngle: .pi / 2 - 2 * .pi * fraction, clockwise: true)
                ctx.strokePath()
            }
            x += labelWidth + ring + gap
        }
        return true
    }
    image.isTemplate = true
    return image
}

struct CardView: View {
    @ObservedObject var model: Model
    var refresh: () -> Void
    var hide: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            ForEach(model.current, id: \.id) { l in
                LimitView(limit: l, now: model.now, large: l.id == model.current.first?.id)
            }
            if let message = model.message {
                Text(message).font(.system(size: 13)).foregroundColor(.white)
                    .fixedSize(horizontal: false, vertical: true)
            }
            HStack(spacing: 14) {
                if isStale(model.updated, now: model.now), let updated = model.updated {
                    Text(tr("Ancien relevé : ", "Old reading: ") + day(updated)).foregroundColor(.hot)
                } else {
                    Text(model.updated.map { tr("Mis à jour à ", "Updated at ") + hour($0) } ?? "")
                }
                Spacer()
                Button(action: refresh) {
                    Image(systemName: model.busy ? "hourglass" : "arrow.clockwise")
                        .frame(width: 22, height: 22).contentShape(Rectangle())
                }
                .help(tr("Actualiser", "Refresh")).accessibilityLabel(tr("Actualiser", "Refresh"))
                Button(action: hide) {
                    Image(systemName: "minus").frame(width: 22, height: 22).contentShape(Rectangle())
                }
                .help(tr("Masquer (reste dans la barre des menus)", "Hide (stays in the menu bar)")).accessibilityLabel(tr("Masquer", "Hide"))
            }
            .buttonStyle(.plain)
            .font(.system(size: 12))
            .foregroundColor(.soft)
        }
        .padding(EdgeInsets(top: 14, leading: 18, bottom: 12, trailing: 18))
        .frame(width: 300)
        .background(RoundedRectangle(cornerRadius: 18, style: .continuous).fill(Color.sea))
        .environment(\.colorScheme, .dark)
    }
}

/// Les boutons réagissent au premier clic, même quand une autre app est active.
final class HostView: NSHostingView<CardView> {
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
}

final class NotificationPresenter: NSObject, UNUserNotificationCenterDelegate {
    func userNotificationCenter(_ center: UNUserNotificationCenter, willPresent notification: UNNotification,
                                withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void) {
        completionHandler([.banner, .sound])
    }
}

// MARK: - App

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    private let model = Model()
    private let presenter = NotificationPresenter()
    private let store = UserDefaults.standard
    private var status: NSStatusItem!
    private var panel: NSPanel!
    private var host: HostView!
    private var updating = false

    func applicationDidFinishLaunching(_ notification: Notification) {
        store.register(defaults: ["floating": true, "alerts": true, "visible": true,
                                  "login": true, "checkUpdates": true, "iconStyle": "jauges"])
        if let data = store.data(forKey: "limits"), let saved = try? JSONDecoder().decode([Limit].self, from: data) {
            model.limits = saved
            model.updated = store.object(forKey: "updated") as? Date
            model.message = nil
        }

        status = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        status.button?.image = NSImage(systemSymbolName: "gauge", accessibilityDescription: "Jauge de conso")

        host = HostView(rootView: CardView(model: model,
                                           refresh: { [weak self] in self?.refresh() },
                                           hide: { [weak self] in self?.toggleWidget() }))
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
        if store.bool(forKey: "visible") { panel.orderFrontRegardless() }

        let center = UNUserNotificationCenter.current()
        center.delegate = presenter
        center.requestAuthorization(options: [.alert, .sound]) { _, _ in }

        // À chaque nouvelle version, l'app a été remplacée : on réinscrit l'ouverture au démarrage.
        if store.string(forKey: "lastRunVersion") != appVersion {
            store.set(appVersion, forKey: "lastRunVersion")
            if store.bool(forKey: "login") { try? SMAppService.mainApp.register() }
        }

        update()
        refresh()
        Timer.scheduledTimer(timeInterval: 300, target: self, selector: #selector(refresh), userInfo: nil, repeats: true)
        Timer.scheduledTimer(timeInterval: 30, target: self, selector: #selector(update), userInfo: nil, repeats: true)
        // Utilisé par la CI pour vérifier que l'app sait se remplacer elle-même.
        if CommandLine.arguments.contains("--relaunch") { try? relaunch() }
        NSWorkspace.shared.notificationCenter.addObserver(self, selector: #selector(refresh),
                                                          name: NSWorkspace.didWakeNotification, object: nil)
    }

    /// Rouvrir l'app depuis Spotlight ou le Finder réaffiche le widget.
    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        if !panel.isVisible { toggleWidget() }
        return true
    }

    @objc private func refresh() {
        checkForUpdate()
        guard !model.busy else { return }
        model.busy = true
        DispatchQueue.global(qos: .utility).async { [weak self] in
            let reading = fetchUsage()
            let account = fetchAccount()
            DispatchQueue.main.async { [weak self] in self?.apply(reading, account: account) }
        }
    }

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

    private func notify(_ id: String, _ title: String, _ body: String) {
        let content = UNMutableNotificationContent()
        content.title = title
        content.body = body
        content.sound = .default
        UNUserNotificationCenter.current().add(UNNotificationRequest(identifier: id, content: content, trigger: nil))
    }

    private func apply(_ reading: Reading, account: String?) {
        model.busy = false
        store.set(account, forKey: "account")
        switch reading {
        case .ok(let limits):
            model.limits = limits
            model.updated = Date()
            model.message = nil
            store.set(try? JSONEncoder().encode(limits), forKey: "limits")
            store.set(model.updated, forKey: "updated")
            alert(limits)
        case .fail(let text):
            model.message = text
        }
        update()
    }

    private func alert(_ limits: [Limit]) {
        guard store.bool(forKey: "alerts") else { return }
        var sent = store.dictionary(forKey: "sent") as? [String: Int] ?? [:]
        let today = Date().timeIntervalSince1970 / 3600
        sent = sent.filter { (Double($0.key.components(separatedBy: "|").last ?? "") ?? 0) > today - 24 }
        for l in limits {
            let step = l.pct >= 95 ? 95 : l.pct >= 80 ? 80 : 0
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
        if let s = limits.first(where: { $0.isSession }) { items.append((label: "5h", pct: s.pct)) }
        if let w = limits.filter({ $0.isWeek }).map({ $0.pct }).max() { items.append((label: tr("7j", "7d"), pct: w)) }
        let style = store.string(forKey: "iconStyle")
        status.button?.title = ""
        if items.isEmpty {
            status.button?.image = NSImage(systemSymbolName: "gauge", accessibilityDescription: "Jauge de conso")
        } else if style == "texte" {
            status.button?.image = nil
            status.button?.font = NSFont.monospacedDigitSystemFont(ofSize: NSFont.menuBarFont(ofSize: 0).pointSize, weight: .regular)
            status.button?.title = items.map { $0.label + " " + percent($0.pct) }.joined(separator: "  ")
        } else {
            status.button?.image = style == "anneaux" ? menuBarRings(items) : menuBarImage(items)
        }
        var summary = items.map { $0.label + tr(" : ", ": ") + percent($0.pct) }.joined(separator: ", ")
        let stale = isStale(model.updated, now: model.now)
        status.button?.appearsDisabled = stale
        if stale, let updated = model.updated { summary += tr(" (ancien relevé : ", " (old reading: ") + day(updated) + ")" }
        status.button?.toolTip = tr("Consommation Claude ", "Claude usage ") + summary
        status.button?.setAccessibilityLabel(tr("Consommation Claude ", "Claude usage ") + summary)
        status.menu = buildMenu(limits)
        DispatchQueue.main.async { [weak self] in self?.fit() }
    }

    private func buildMenu(_ limits: [Limit]) -> NSMenu {
        let menu = NSMenu()
        func add(_ title: String, _ action: Selector?, on: Bool? = nil, key: String = "") {
            let item = NSMenuItem(title: title, action: action, keyEquivalent: key)
            if action != nil { item.target = self }
            if let on = on { item.state = on ? .on : .off }
            menu.addItem(item)
        }
        let account = store.string(forKey: "account")
        if let account = account { add(tr("Compte : ", "Account: ") + account, nil) }
        for l in limits {
            add(describe(l), nil)
        }
        if !limits.isEmpty || account != nil { menu.addItem(.separator()) }
        add(panel.isVisible ? tr("Masquer le widget", "Hide widget") : tr("Afficher le widget", "Show widget"), #selector(toggleWidget))
        add(tr("Toujours au premier plan", "Always on top"), #selector(toggleFloating), on: store.bool(forKey: "floating"))
        let styles = NSMenu()
        for (key, title) in [("jauges", tr("Jauges", "Gauges")), ("anneaux", tr("Anneaux", "Rings")), ("texte", tr("Texte", "Text"))] {
            let item = NSMenuItem(title: title, action: #selector(setIconStyle(_:)), keyEquivalent: "")
            item.target = self
            item.representedObject = key
            item.state = store.string(forKey: "iconStyle") == key ? .on : .off
            styles.addItem(item)
        }
        let styleItem = NSMenuItem(title: tr("Style de l'icône", "Icon style"), action: nil, keyEquivalent: "")
        styleItem.submenu = styles
        menu.addItem(styleItem)
        add(tr("Alertes avant la limite", "Alerts before the limit"), #selector(toggleAlerts), on: store.bool(forKey: "alerts"))
        add(tr("Ouvrir au démarrage du Mac", "Open at login"), #selector(toggleLogin), on: SMAppService.mainApp.status == .enabled)
        menu.addItem(.separator())
        if updating {
            add(tr("Mise à jour en cours…", "Updating…"), nil)
        } else if let version = availableVersion {
            let title = tr("Version \(version) disponible…", "Version \(version) available…")
            add(title, #selector(showUpdate))
            let bold = NSFont.boldSystemFont(ofSize: NSFont.menuFont(ofSize: 0).pointSize)
            menu.items.last?.attributedTitle = NSAttributedString(string: title, attributes: [.font: bold])
        }
        add(tr("Vérifier les mises à jour chaque jour", "Check for updates daily"), #selector(toggleUpdates), on: store.bool(forKey: "checkUpdates"))
        menu.addItem(.separator())
        add(tr("Actualiser", "Refresh"), #selector(refresh), key: "r")
        add(tr("Ouvrir la page Usage", "Open the Usage page"), #selector(openUsage))
        add(tr("Quitter", "Quit"), #selector(quit), key: "q")
        menu.addItem(.separator())
        add("Jauge Conso " + appVersion, nil)
        return menu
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
        if panel.isVisible { panel.orderOut(nil) } else { panel.orderFrontRegardless() }
        store.set(panel.isVisible, forKey: "visible")
        update()
    }
    @objc private func toggleFloating() {
        store.set(!store.bool(forKey: "floating"), forKey: "floating")
        applyLevel()
        update()
    }
    @objc private func setIconStyle(_ sender: NSMenuItem) {
        store.set(sender.representedObject as? String, forKey: "iconStyle")
        update()
    }
    @objc private func toggleAlerts() {
        store.set(!store.bool(forKey: "alerts"), forKey: "alerts")
        update()
    }
    @objc private func toggleLogin() {
        do {
            let enable = SMAppService.mainApp.status != .enabled
            store.set(enable, forKey: "login")
            if enable { try SMAppService.mainApp.register() } else { try SMAppService.mainApp.unregister() }
        } catch {
            SMAppService.openSystemSettingsLoginItems()
        }
        update()
    }
    @objc private func toggleUpdates() {
        store.set(!store.bool(forKey: "checkUpdates"), forKey: "checkUpdates")
        checkForUpdate()
        update()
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
    @objc private func openUsage() {
        if let url = URL(string: "https://claude.ai/settings/usage") { NSWorkspace.shared.open(url) }
    }
    @objc private func quit() { NSApp.terminate(nil) }
}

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
    let versions = isNewer("1.10.0", than: "1.9") && isNewer("1.1.0", than: "1.0") && !isNewer("1.1", than: "1.1.0")
        && !isNewer("1.0.9", than: "1.1.0") && cleanVersion("v1.2.0") == "1.2.0" && cleanVersion("v1.2; rm") == nil
    if !versions { print("Échec du test : comparaison de versions") }
    return versions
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
        Limit(id: "w", name: tr("Semaine", "Week"), pct: 61, reset: now.addingTimeInterval(50 * 3600), span: week),
        Limit(id: "o", name: tr("Semaine, Opus", "Week, Opus"), pct: 78, reset: now.addingTimeInterval(50 * 3600), span: week)
    ]
    let bar = menuBarImage([(label: "5h", pct: 42), (label: tr("7j", "7d"), pct: 78)])
    let view = VStack(spacing: 18) {
        Image(nsImage: bar).renderingMode(.template).foregroundColor(.white)
            .padding(.horizontal, 14).padding(.vertical, 5)
            .background(RoundedRectangle(cornerRadius: 7).fill(Color(white: 0.16)))
        CardView(model: model, refresh: {}, hide: {})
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
        if args.contains("--print") {
            switch fetchUsage() {
            case .ok(let limits):
                for l in limits { print("  " + describe(l)) }
                exit(0)
            case .fail(let text):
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
