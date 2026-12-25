import AppKit
import SwiftUI

// MARK: - Widget

extension Color {
    static let sea = Color(red: 0.039, green: 0.145, blue: 0.251)
    static let track = Color(red: 0.114, green: 0.255, blue: 0.388)
    static let sky = Color(red: 0.561, green: 0.827, blue: 1)
    static let hot = Color(red: 1, green: 0.361, blue: 0.541)
    static let soft = Color(red: 0.725, green: 0.804, blue: 0.878)
}

/// Couleurs des barres proposées dans les réglages. Teinte claire sur le bleu nuit, plus soutenue sur le verre.
func accentChoices() -> [(key: String, name: String)] {
    [("bleu", tr("Bleu", "Blue")), ("orange", tr("Orange", "Orange")), ("vert", tr("Vert", "Green")), ("violet", tr("Violet", "Purple")),
     ("progression", tr("Progression (vert à rouge)", "Progress (green to red)"))]
}
func accentColor(_ key: String, glass: Bool) -> Color {
    switch key {
    case "orange": return glass ? Color(red: 0.80, green: 0.40, blue: 0.26) : Color(red: 1, green: 0.68, blue: 0.52)
    case "vert": return glass ? Color(red: 0.12, green: 0.56, blue: 0.30) : Color(red: 0.56, green: 0.90, blue: 0.62)
    case "violet": return glass ? Color(red: 0.52, green: 0.33, blue: 0.85) : Color(red: 0.80, green: 0.70, blue: 1)
    default: return glass ? Color(red: 0.04, green: 0.45, blue: 0.90) : .sky
    }
}

/// Couleurs du widget selon son apparence : verre (suit le mode clair ou sombre du Mac) ou bleu nuit.
struct Theme {
    var glass: Bool
    var accent: Color
    var alert: Color
    var ink: Color     // texte principal
    var soft: Color    // texte secondaire
    var track: Color   // partie vide des barres
    var fillInk: Color // texte sur la partie remplie
    var progress: Bool // couleur de chaque barre selon sa conso

    init(look: String, accent key: String) {
        glass = look != "nuit"
        accent = accentColor(key, glass: glass)
        progress = key == "progression"
        alert = glass ? Color(red: 0.88, green: 0.18, blue: 0.36) : .hot
        ink = glass ? .primary : .white
        soft = glass ? .secondary : .soft
        track = glass ? Color.primary.opacity(0.12) : .track
        fillInk = glass ? .white : .sea
    }
}

/// Barre avec le pourcentage écrit dedans. Le texte change de couleur là où la barre est remplie.
struct UsageBar: View {
    var pct: Double
    var elapsed: Double?
    var color: Color
    var height: CGFloat
    var theme: Theme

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
                    theme.track
                    label(theme.ink)
                    ZStack {
                        color
                        label(theme.fillInk)
                    }
                    .mask(alignment: .leading) { Rectangle().frame(width: filled) }
                }
                .clipShape(RoundedRectangle(cornerRadius: height * 0.3, style: .continuous))
            }
            .frame(height: height)
            if let e = elapsed {
                GeometryReader { geo in
                    Image(systemName: "arrowtriangle.up.fill")
                        .font(.system(size: 7))
                        .foregroundColor(theme.ink)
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

/// Points de la courbe : début de la fenêtre à 0 %, relevés enregistrés, puis la valeur actuelle.
func chartPoints(_ history: [[Double]], limit: Limit, now: Date) -> [(t: Date, pct: Double)]? {
    guard let reset = limit.reset, limit.span > 0 else { return nil }
    let start = reset.addingTimeInterval(-limit.span)
    let saved = history.compactMap { e -> (t: Date, pct: Double)? in
        guard e.count == 2 else { return nil }
        let t = Date(timeIntervalSince1970: e[0])
        return t > start && t < now ? (t, e[1]) : nil
    }
    let first: (t: Date, pct: Double) = (start, 0)
    return [first] + saved + [(now, limit.pct)]
}

/// Budget du jour pour finir la semaine juste à 100 % : ce qui restait en début de journée, divisé par les jours restants.
/// Rend ce qui est permis aujourd'hui et ce qui est déjà utilisé, en points de pourcentage.
func dailyBudget(_ l: Limit, history: [[Double]], now: Date, calendar: Calendar = .current) -> (allowed: Double, used: Double)? {
    guard l.kind == "week", let reset = l.reset, reset > now, l.span > 0 else { return nil }
    let start = reset.addingTimeInterval(-l.span)
    let dayStart = max(calendar.startOfDay(for: now), start)
    let points = history.filter { $0.count == 2 && $0[0] >= start.timeIntervalSince1970 }
    let atDayStart: Double
    if dayStart == start {
        atDayStart = 0
    } else if let before = points.last(where: { $0[0] <= dayStart.timeIntervalSince1970 }) {
        atDayStart = before[1]
    } else {
        // Aucun relevé avant aujourd'hui (app installée dans la journée) : on part du premier relevé connu.
        atDayStart = points.first?[1] ?? l.pct
    }
    let days = max(1, (reset.timeIntervalSince(dayStart) / 86400).rounded(.up))
    return (max(0, 100 - atDayStart) / days, max(0, l.pct - atDayStart))
}

/// Courbe de la semaine : la conso relevée depuis la remise à zéro, et en pointillés un rythme régulier qui finit à 100 %.
struct WeekChart: View {
    var points: [(t: Date, pct: Double)]
    var end: Date
    var color: Color
    var theme: Theme

    var body: some View {
        GeometryReader { geo in
            let w = geo.size.width, h = geo.size.height
            let start = points.first?.t ?? end
            let span = max(1, end.timeIntervalSince(start))
            let spots = points.map { pt in
                CGPoint(x: w * CGFloat(min(1, max(0, pt.t.timeIntervalSince(start) / span))),
                        y: h * CGFloat(1 - min(100, max(0, pt.pct)) / 100))
            }
            ZStack {
                Path { p in
                    p.move(to: CGPoint(x: 0, y: h))
                    p.addLine(to: CGPoint(x: w, y: 0))
                }
                .stroke(theme.soft.opacity(0.7), style: StrokeStyle(lineWidth: 1, dash: [3, 3]))
                Path { p in
                    guard let first = spots.first, let last = spots.last else { return }
                    p.move(to: CGPoint(x: first.x, y: h))
                    for s in spots { p.addLine(to: s) }
                    p.addLine(to: CGPoint(x: last.x, y: h))
                    p.closeSubpath()
                }
                .fill(color.opacity(0.22))
                Path { p in
                    guard let first = spots.first else { return }
                    p.move(to: first)
                    for s in spots.dropFirst() { p.addLine(to: s) }
                }
                .stroke(color, style: StrokeStyle(lineWidth: 1.6, lineCap: .round, lineJoin: .round))
            }
        }
        .frame(height: 34)
        .help(tr("Ta conso depuis la remise à zéro. En pointillés : un rythme régulier jusqu'à 100 %.",
                 "Your usage since the reset. Dotted: a steady pace up to 100%."))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(tr("Courbe de la semaine", "This week's curve"))
    }
}

struct LimitView: View {
    var limit: Limit
    var now: Date
    var large: Bool
    var compact: Bool
    var theme: Theme
    var alertAt: Int
    var chart: [(t: Date, pct: Double)]?
    var budget: (allowed: Double, used: Double)?
    var dial = false

    var body: some View {
        let p = pace(limit, now: now)
        let alert = limit.pct >= Double(alertAt) || p.risk
        let color = theme.progress ? progressTint(limit.pct) : alert ? theme.alert : theme.accent
        if compact {
            HStack(spacing: 10) {
                Text(limit.name).font(.system(size: 13, weight: .medium)).foregroundColor(theme.ink)
                    .lineLimit(1).minimumScaleFactor(0.8).frame(width: 92, alignment: .leading)
                UsageBar(pct: limit.pct, elapsed: nil, color: color, height: 18, theme: theme)
                Text(limit.reset.map { remaining($0.timeIntervalSince(now)) } ?? "–")
                    .font(.system(size: 11)).monospacedDigit().foregroundColor(theme.soft)
                    .frame(width: 52, alignment: .trailing)
            }
            .help(p.text ?? "")
        } else {
            VStack(alignment: .leading, spacing: 5) {
                HStack {
                    Text(limit.name).font(.system(size: 14, weight: .medium)).foregroundColor(theme.ink)
                    Spacer()
                    Text(limit.reset.map { tr("reste ", "") + remaining($0.timeIntervalSince(now)) + tr("", " left") } ?? tr("pas de fenêtre en cours", "no active window"))
                        .font(.system(size: 12)).foregroundColor(theme.soft)
                }
                if dial {
                    HStack(alignment: .bottom, spacing: 14) {
                        Dial(pct: limit.pct, size: large ? 104 : 80, theme: theme)
                        Text(percent(limit.pct))
                            .font(.system(size: large ? 28 : 22, weight: .semibold)).monospacedDigit()
                            .foregroundColor(theme.progress ? theme.ink : color)
                            .padding(.bottom, 2)
                        Spacer(minLength: 0)
                    }
                } else {
                    UsageBar(pct: limit.pct, elapsed: p.elapsed, color: color, height: large ? 30 : 22, theme: theme)
                }
                if let points = chart, let reset = limit.reset {
                    WeekChart(points: points, end: reset, color: color, theme: theme)
                }
                if let b = budget {
                    let left = b.allowed - b.used
                    Text(left >= 0
                         ? tr("Aujourd'hui : encore ", "Today: ") + percent(left) + tr(" sur ", " left of ") + percent(b.allowed)
                         : tr("Aujourd'hui : ", "Today: ") + percent(-left) + tr(" au-delà du budget de ", " over the budget of ") + percent(b.allowed))
                        .font(.system(size: 12, weight: .medium)).foregroundColor(left >= 0 ? theme.ink : theme.alert)
                        .help(tr("Ce que tu peux utiliser aujourd'hui pour finir la semaine juste à 100 %.",
                                 "What you can use today to end the week right at 100%."))
                }
                if let note = p.text {
                    Text(note).font(.system(size: 12)).foregroundColor(theme.soft)
                }
            }
        }
    }
}

/// Verre dépoli du système, pour les versions de macOS sans Liquid Glass.
struct FrostedGlass: NSViewRepresentable {
    func makeNSView(context: Context) -> NSVisualEffectView {
        let view = NSVisualEffectView()
        view.material = .popover
        view.blendingMode = .behindWindow
        view.state = .active
        let radius: CGFloat = 18
        let mask = NSImage(size: NSSize(width: radius * 2 + 1, height: radius * 2 + 1), flipped: false) { rect in
            NSColor.black.setFill()
            NSBezierPath(roundedRect: rect, xRadius: radius, yRadius: radius).fill()
            return true
        }
        mask.capInsets = NSEdgeInsets(top: radius, left: radius, bottom: radius, right: radius)
        mask.resizingMode = .stretch
        view.maskImage = mask
        return view
    }
    func updateNSView(_ nsView: NSVisualEffectView, context: Context) {}
}

/// Zone vide du widget qui le déplace quand on la fait glisser. Le Liquid Glass et le verre dépoli
/// captent les clics, ce qui empêchait le déplacement par le fond de la fenêtre.
struct DragArea: NSViewRepresentable {
    final class Handle: NSView {
        override var mouseDownCanMoveWindow: Bool { true }
        override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
        override func mouseDown(with event: NSEvent) { window?.performDrag(with: event) }
    }
    func makeNSView(context: Context) -> NSView { Handle() }
    func updateNSView(_ nsView: NSView, context: Context) {}
}

/// Fond du widget : Liquid Glass sur macOS 26 et suivants, verre dépoli avant, ou le bleu nuit d'origine.
struct CardBackground: ViewModifier {
    var glass: Bool
    var bare = false

    @ViewBuilder
    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: 18, style: .continuous)
        if bare {
            content
        } else if !glass {
            content.background(shape.fill(Color.sea))
        } else {
            // Le Liquid Glass demande le SDK de macOS 26 : un Mac plus ancien compile la version en verre dépoli.
            #if compiler(>=6.2)
            if #available(macOS 26.0, *) {
                content.glassEffect(.regular, in: shape)
            } else {
                content.background(FrostedGlass())
            }
            #else
            content.background(FrostedGlass())
            #endif
        }
    }
}

struct CardView: View {
    @ObservedObject var model: Model
    var refresh: () -> Void
    var hide: () -> Void
    /// Apparence imposée, pour l'image du README.
    var forcedLook: String?
    /// Sans fond propre : dans le popover, c'est macOS qui dessine le verre.
    var bare = false

    /// Règle le problème affiché (connexion, installation de Claude Code).
    var fix: (Problem) -> Void

    init(model: Model, refresh: @escaping () -> Void, hide: @escaping () -> Void, fix: @escaping (Problem) -> Void = { _ in },
         forcedLook: String? = nil, bare: Bool = false) {
        self.model = model
        self.refresh = refresh
        self.hide = hide
        self.fix = fix
        self.forcedLook = forcedLook
        self.bare = bare
    }

    @Environment(\.colorScheme) private var systemScheme
    @AppStorage("look") private var look = "verre"
    @AppStorage("accent") private var accent = "bleu"
    @AppStorage("compact") private var compact = false
    @AppStorage("dial") private var dial = false
    @AppStorage("showChart") private var showChart = true
    @AppStorage("showBudget") private var showBudget = true
    @AppStorage("alertLow") private var alertLow = 80
    @AppStorage("widgetSession") private var showSession = true
    @AppStorage("widgetWeek") private var showWeek = true
    @AppStorage("widgetModel") private var showModel = true

    private var shown: [Limit] {
        let wanted = ["session": showSession, "week": showWeek, "model": showModel]
        return model.current.filter { wanted[$0.kind] ?? true }
    }

    var body: some View {
        let theme = Theme(look: bare ? "verre" : forcedLook ?? look, accent: accent)
        let limits = shown
        VStack(alignment: .leading, spacing: compact ? 9 : 14) {
            ForEach(limits, id: \.id) { l in
                LimitView(limit: l, now: model.now, large: l.id == limits.first?.id, compact: compact, theme: theme, alertAt: alertLow,
                          chart: showChart && !compact && l.kind == "week" ? chartPoints(model.history, limit: l, now: model.now) : nil,
                          budget: showBudget && !compact ? dailyBudget(l, history: model.history, now: model.now) : nil,
                          dial: dial && !compact)
            }
            if let message = model.message {
                Text(message).font(.system(size: 13)).foregroundColor(theme.ink)
                    .fixedSize(horizontal: false, vertical: true)
                if let problem = model.problem {
                    Button(fixLabel(problem)) { fix(problem) }
                        .controlSize(.regular)
                        .buttonStyle(.borderedProminent)
                }
            }
            HStack(spacing: 14) {
                if isStale(model.updated, now: model.now), let updated = model.updated {
                    Text(tr("Ancien relevé : ", "Old reading: ") + day(updated)).foregroundColor(theme.alert)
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
                .help(bare ? tr("Fermer", "Close") : tr("Masquer (reste dans la barre des menus, ⌥⌘J)", "Hide (stays in the menu bar, ⌥⌘J)"))
                .accessibilityLabel(bare ? tr("Fermer", "Close") : tr("Masquer", "Hide"))
            }
            .buttonStyle(.plain)
            .font(.system(size: 12))
            .foregroundColor(theme.soft)
        }
        .padding(EdgeInsets(top: compact ? 12 : 14, leading: 18, bottom: compact ? 10 : 12, trailing: 18))
        .frame(width: 300)
        .background(bare ? nil : DragArea())
        .modifier(CardBackground(glass: theme.glass, bare: bare))
        .environment(\.colorScheme, theme.glass ? systemScheme : .dark)
    }
}

/// Les boutons réagissent au premier clic, même quand une autre app est active.
final class HostView: NSHostingView<CardView> {
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
}

/// Couleur de progression d'une jauge, pour le widget.
func progressTint(_ pct: Double) -> Color {
    let c = progressSteps[progressStep(pct)]
    return Color(.sRGB, red: Double(c.r), green: Double(c.g), blue: Double(c.b))
}

/// Cadran à aiguille : cinq zones du vert au rouge, et l'aiguille sur la conso.
struct Dial: View {
    var pct: Double
    var size: CGFloat
    var theme: Theme

    /// Point du demi-cercle : 0 à gauche, 1 à droite, en passant par le haut.
    private func spot(_ f: Double, _ r: CGFloat, _ c: CGPoint) -> CGPoint {
        let a = Double.pi * (1 + f)
        return CGPoint(x: c.x + r * CGFloat(cos(a)), y: c.y + r * CGFloat(sin(a)))
    }

    var body: some View {
        let ring = size * 0.16
        let r = size / 2 - ring / 2
        let c = CGPoint(x: size / 2, y: size / 2)
        let f = min(100, max(0, pct)) / 100
        ZStack {
            ForEach(0..<5, id: \.self) { i in
                Path { p in
                    let from = Double(i) / 5 + 0.006, to = Double(i + 1) / 5 - 0.006
                    p.move(to: spot(from, r, c))
                    for k in 1...12 { p.addLine(to: spot(from + (to - from) * Double(k) / 12, r, c)) }
                }
                .stroke(progressTint(Double(i) * 20 + 1).opacity(progressStep(pct) >= i ? 1 : 0.35),
                        style: StrokeStyle(lineWidth: ring, lineCap: .butt))
            }
            Path { p in
                let tip = spot(f, r * 0.95, c)
                let side = size * 0.035
                let a = Double.pi * (1 + f) + .pi / 2
                let dx = side * CGFloat(cos(a)), dy = side * CGFloat(sin(a))
                p.move(to: CGPoint(x: c.x + dx, y: c.y + dy))
                p.addLine(to: tip)
                p.addLine(to: CGPoint(x: c.x - dx, y: c.y - dy))
                p.closeSubpath()
            }
            .fill(theme.ink)
            Circle().fill(theme.ink).frame(width: size * 0.12, height: size * 0.12).position(c)
            Circle().fill(theme.track).frame(width: size * 0.05, height: size * 0.05).position(c)
        }
        .frame(width: size, height: size * 0.6, alignment: .top)
        .clipped()
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(percent(pct))
    }
}
