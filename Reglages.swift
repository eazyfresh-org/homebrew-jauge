import AppKit
import Carbon
import SwiftUI
import UniformTypeIdentifiers

// MARK: - Réglages

/// Vrai quand le widget peut utiliser le Liquid Glass : macOS 26 ou plus, et une app compilée avec son SDK.
var liquidGlass: Bool {
    #if compiler(>=6.2)
    if #available(macOS 26.0, *) { return true }
    #endif
    return false
}

/// Fenêtre Réglages (⌘,). Chaque choix s'applique tout de suite.
struct SettingsView: View {
    @AppStorage("login") private var login = true
    @AppStorage("look") private var look = "verre"
    @AppStorage("accent") private var accent = "bleu"
    @AppStorage("compact") private var compact = false
    @AppStorage("showChart") private var showChart = true
    @AppStorage("opacity") private var opacity = 1.0
    @AppStorage("floating") private var floating = true
    @AppStorage("widgetSession") private var widgetSession = true
    @AppStorage("widgetWeek") private var widgetWeek = true
    @AppStorage("widgetModel") private var widgetModel = true
    @AppStorage("iconStyle") private var iconStyle = "jauges"
    @AppStorage("menuSession") private var menuSession = true
    @AppStorage("menuWeek") private var menuWeek = true
    @AppStorage("alerts") private var alerts = true
    @AppStorage("alertLow") private var alertLow = 80
    @AppStorage("alertHigh") private var alertHigh = 95
    @AppStorage("refreshMinutes") private var minutes = 5
    @AppStorage("hotkey") private var hotkey = true
    @AppStorage("checkUpdates") private var checkUpdates = true
    @AppStorage("popover") private var popover = false
    @AppStorage("resetAlerts") private var resetAlerts = true
    @AppStorage("quiet") private var quiet = false
    @AppStorage("quietFrom") private var quietFrom = 22
    @AppStorage("quietTo") private var quietTo = 8
    @AppStorage("showBudget") private var showBudget = true
    @AppStorage("colorIcon") private var colorIcon = false
    /// Lu à chaque affichage. Pas de propriété State : avec les Command Line Tools utilisés par Homebrew,
    /// les macros de SwiftUI n'ont pas leur plugin et la compilation échoue.
    private var weeks: [[Double]] {
        (UserDefaults.standard.array(forKey: scopedKey("weeks")) as? [[Double]] ?? []).filter { $0.count == 2 }
    }

    private var hours: some View {
        ForEach(0..<24, id: \.self) { h in Text(tr("\(h) h", "\(h):00")).tag(h) }
    }

    var body: some View {
        Form {
            AccountsSection()
            Section(tr("Widget", "Widget")) {
                Picker(tr("Apparence", "Appearance"), selection: $look) {
                    Text(liquidGlass ? "Liquid Glass" : tr("Verre dépoli", "Frosted glass")).tag("verre")
                    Text(tr("Bleu nuit", "Night blue")).tag("nuit")
                }
                Picker(tr("Couleur des barres", "Bar color"), selection: $accent) {
                    ForEach(accentChoices(), id: \.key) { choice in Text(choice.name).tag(choice.key) }
                }
                Toggle(tr("Affichage compact", "Compact layout"), isOn: $compact)
                Toggle(tr("Courbe de la semaine", "This week's curve"), isOn: $showChart).disabled(compact)
                Toggle(tr("Budget du jour", "Today's budget"), isOn: $showBudget).disabled(compact)
                Slider(value: $opacity, in: 0.3...1) { Text(tr("Opacité", "Opacity")) }
                Toggle(tr("Toujours au premier plan", "Always on top"), isOn: $floating)
            }
            Section(tr("Jauges du widget", "Widget gauges")) {
                Toggle(tr("Session de 5 h", "5-hour session"), isOn: $widgetSession)
                Toggle(tr("Semaine, tous modèles", "Week, all models"), isOn: $widgetWeek)
                Toggle(tr("Semaine par modèle (Opus…)", "Week per model (Opus…)"), isOn: $widgetModel)
            }
            Section {
                Picker(tr("Style de l'icône", "Icon style"), selection: $iconStyle) {
                    Text(tr("Jauges", "Gauges")).tag("jauges")
                    Text(tr("Anneaux", "Rings")).tag("anneaux")
                    Text(tr("Texte", "Text")).tag("texte")
                }
                Toggle(tr("Session de 5 h", "5-hour session"), isOn: $menuSession)
                Toggle(tr("Semaine", "Week"), isOn: $menuWeek)
                Toggle(tr("Jauges en orange puis en rouge aux seuils d'alerte", "Gauges turn orange then red at the alert thresholds"), isOn: $colorIcon)
                Toggle(tr("Un clic sur l'icône ouvre le widget juste en dessous", "Clicking the icon opens the widget right below"), isOn: $popover)
            } header: {
                Text(tr("Barre des menus", "Menu bar"))
            } footer: {
                Text(tr("Avec cette option, le menu s'ouvre d'un clic droit.", "With this option, right-click to open the menu."))
                    .font(.caption).foregroundColor(.secondary)
            }
            Section {
                Toggle(tr("Alertes avant la limite", "Alerts before the limit"), isOn: $alerts)
                Stepper(value: $alertLow, in: 50...max(50, alertHigh - 5), step: 5) {
                    Text(tr("Première alerte à ", "First alert at ") + percent(Double(alertLow)))
                }
                .disabled(!alerts)
                Stepper(value: $alertHigh, in: min(100, alertLow + 5)...100, step: 5) {
                    Text(tr("Deuxième alerte à ", "Second alert at ") + percent(Double(alertHigh)))
                }
                .disabled(!alerts)
                Toggle(tr("Prévenir quand une limite repart de zéro", "Tell me when a limit resets to zero"), isOn: $resetAlerts)
                    .disabled(!alerts)
                Toggle(tr("Pas d'alerte la nuit", "No alerts at night"), isOn: $quiet)
                    .disabled(!alerts)
                if quiet {
                    Picker(tr("De", "From"), selection: $quietFrom) { hours }
                    Picker(tr("À", "To"), selection: $quietTo) { hours }
                }
            } header: {
                Text(tr("Alertes", "Alerts"))
            } footer: {
                Text(tr("La barre passe aussi en rouge à partir de la première alerte. Une alerte tombée pendant la nuit arrive au réveil.",
                        "The bar also turns red from the first alert. An alert due during the night arrives in the morning."))
                    .font(.caption).foregroundColor(.secondary)
            }
            Section(tr("Général", "General")) {
                Picker(tr("Actualiser toutes les", "Refresh every"), selection: $minutes) {
                    ForEach([2, 5, 10, 15, 30], id: \.self) { m in Text("\(m) min").tag(m) }
                }
                Toggle(tr("Afficher ou masquer le widget avec ⌥⌘J", "Show or hide the widget with ⌥⌘J"), isOn: $hotkey)
                Toggle(tr("Ouvrir au démarrage du Mac", "Open at login"), isOn: $login)
                Toggle(tr("Vérifier les mises à jour chaque jour", "Check for updates daily"), isOn: $checkUpdates)
            }
            Section(tr("Semaines passées", "Past weeks")) {
                if weeks.isEmpty {
                    Text(tr("Ta conso de chaque semaine terminée s'affichera ici.", "Your usage for each finished week will show here."))
                        .foregroundColor(.secondary)
                } else {
                    ForEach(weeks.reversed(), id: \.self) { w in
                        PastWeekRow(start: Date(timeIntervalSince1970: w[0]), pct: w[1])
                    }
                    LabeledContent(tr("Moyenne", "Average"), value: percent(weeks.map { $0[1] }.reduce(0, +) / Double(weeks.count)))
                }
                HStack {
                    Text(tr("Exporter en CSV", "Export as CSV"))
                    Spacer()
                    Button(tr("Semaines", "Weeks")) { exportWeeks() }.disabled(weeks.isEmpty)
                    Button(tr("Relevés (8 jours)", "Readings (8 days)")) { exportReadings() }
                }
            }
        }
        .formStyle(.grouped)
        // Le formulaire défile : la fenêtre tient sur un petit écran (MacBook 13 pouces).
        .frame(width: 440)
        .frame(minHeight: 280, idealHeight: 660)
    }
}

/// Enregistre un CSV là où l'utilisateur le choisit.
@MainActor
func saveCSV(_ name: String, header: String, rows: [[Double]], dateFormat: String) {
    let f = DateFormatter()
    f.locale = Locale(identifier: "en_US_POSIX")
    f.dateFormat = dateFormat
    let lines = rows.filter { $0.count == 2 }.map { f.string(from: Date(timeIntervalSince1970: $0[0])) + "," + String(format: "%.1f", $0[1]) }
    let panel = NSSavePanel()
    panel.nameFieldStringValue = name
    panel.allowedContentTypes = [.commaSeparatedText]
    NSApp.activate(ignoringOtherApps: true)
    guard panel.runModal() == .OK, let url = panel.url else { return }
    try? ([header] + lines).joined(separator: "\n").appending("\n").write(to: url, atomically: true, encoding: .utf8)
}

@MainActor
func exportWeeks() {
    saveCSV(tr("semaines-claude.csv", "claude-weeks.csv"), header: tr("debut_semaine,pourcentage", "week_start,percent"),
            rows: UserDefaults.standard.array(forKey: scopedKey("weeks")) as? [[Double]] ?? [], dateFormat: "yyyy-MM-dd")
}

@MainActor
func exportReadings() {
    saveCSV(tr("releves-claude.csv", "claude-readings.csv"), header: tr("date,pourcentage_semaine", "date,week_percent"),
            rows: UserDefaults.standard.array(forKey: scopedKey("history")) as? [[Double]] ?? [], dateFormat: "yyyy-MM-dd HH:mm")
}

/// Ligne d'une semaine terminée : sa date de début et sa conso finale, avec une petite barre.
struct PastWeekRow: View {
    var start: Date
    var pct: Double

    var body: some View {
        HStack(spacing: 12) {
            Text(tr("Semaine du ", "Week of ") + localDate(start, "EEEdMMM"))
            Spacer()
            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Capsule().fill(Color.primary.opacity(0.12))
                    Capsule().fill(pct >= 100 ? Color.red : Color.accentColor)
                        .frame(width: geo.size.width * CGFloat(min(100, max(0, pct)) / 100))
                }
            }
            .frame(width: 90, height: 6)
            Text(percent(pct)).monospacedDigit().frame(width: 44, alignment: .trailing)
        }
    }
}

/// Raccourci global ⌥⌘J. Carbon ne demande aucune autorisation d'accessibilité, contrairement à l'écoute du clavier.
final class HotKey {
    static var action: (() -> Void)?
    private var ref: EventHotKeyRef?
    private var handler: EventHandlerRef?

    func register() {
        guard ref == nil else { return }
        var spec = EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))
        InstallEventHandler(GetApplicationEventTarget(), { _, _, _ in
            HotKey.action?()
            return OSStatus(noErr)
        }, 1, &spec, nil, &handler)
        let id = EventHotKeyID(signature: OSType(0x4A41_5547), id: 1) // « JAUG »
        RegisterEventHotKey(UInt32(kVK_ANSI_J), UInt32(cmdKey | optionKey), id, GetApplicationEventTarget(), 0, &ref)
    }

    func unregister() {
        if let r = ref { UnregisterEventHotKey(r) }
        if let h = handler { RemoveEventHandler(h) }
        ref = nil
        handler = nil
    }
}
