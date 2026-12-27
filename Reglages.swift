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

/// Hauteur d'un onglet : la sienne, ou moins sur un petit écran (le formulaire défile alors).
func tabHeight(_ wanted: CGFloat) -> CGFloat {
    min(wanted, (NSScreen.main?.visibleFrame.height ?? 800) - 120)
}

/// Présentation commune des onglets des Réglages.
struct SettingsTab<Content: View>: View {
    var height: CGFloat
    @ViewBuilder var content: Content

    var body: some View {
        Form { content }
            .formStyle(.grouped)
            .frame(width: 460, height: tabHeight(height))
    }
}

/// Onglets de la fenêtre Réglages (⌘,), dans une barre d'outils comme les apps d'Apple. Chaque choix s'applique tout de suite.
@MainActor
func settingsTabs(checkSetup: @escaping () -> Void) -> NSTabViewController {
    let tabs = NSTabViewController()
    tabs.tabStyle = .toolbar
    func add<V: View>(_ title: String, _ symbol: String, _ view: V) {
        let hosting = NSHostingController(rootView: view)
        hosting.sizingOptions = [.preferredContentSize]
        let item = NSTabViewItem(viewController: hosting)
        item.label = title
        item.image = NSImage(systemSymbolName: symbol, accessibilityDescription: title)
        tabs.addTabViewItem(item)
    }
    add(tr("Général", "General"), "gearshape", GeneralTab(checkSetup: checkSetup))
    add(tr("Widget", "Widget"), "rectangle.on.rectangle", WidgetTab())
    add(tr("Barre des menus", "Menu bar"), "menubar.rectangle", MenuBarTab())
    add(tr("Alertes", "Alerts"), "bell.badge", AlertsTab())
    add(tr("Comptes", "Accounts"), "person.2", AccountsTab())
    add(tr("Historique", "History"), "chart.bar.xaxis", HistoryTab())
    return tabs
}

struct GeneralTab: View {
    var checkSetup: () -> Void
    @AppStorage("login") private var login = true
    @AppStorage("refreshMinutes") private var minutes = 5
    @AppStorage("hotkey") private var hotkey = true
    @AppStorage("checkUpdates") private var checkUpdates = true
    @AppStorage("signal") private var signal = false
    @AppStorage("saveEnergy") private var saveEnergy = true

    var body: some View {
        SettingsTab(height: signalAvailable ? 470 : 340) {
            Section {
                Picker(tr("Actualiser toutes les", "Refresh every"), selection: $minutes) {
                    ForEach([2, 5, 10, 15, 30], id: \.self) { m in Text("\(m) min").tag(m) }
                }
                Toggle(tr("Afficher ou masquer le widget avec ⌥⌘J", "Show or hide the widget with ⌥⌘J"), isOn: $hotkey)
                Toggle(tr("Ouvrir au démarrage du Mac", "Open at login"), isOn: $login)
                Toggle(tr("Vérifier les mises à jour chaque jour", "Check for updates daily"), isOn: $checkUpdates)
            }
            Section {
                Toggle(tr("Économiser l'énergie", "Save energy"), isOn: $saveEnergy)
            } footer: {
                Text(tr("Lectures deux fois plus espacées sur batterie, trois fois en mode Économie d'énergie, et encore deux fois quand tu n'utilises pas le Mac.",
                        "Readings twice as far apart on battery, three times in Low Power Mode, and twice again when you're not using the Mac."))
                    .font(.caption).foregroundColor(.secondary)
            }
            Section {
                LabeledContent(tr("Claude Code et notifications", "Claude Code and notifications")) {
                    Button(tr("Vérifier l'installation…", "Check setup…"), action: checkSetup)
                }
            }
            if signalAvailable {
                Section {
                    Toggle(tr("Envoyer un signal anonyme par jour", "Send an anonymous daily signal"),
                           isOn: Binding(get: { signal }, set: { on in
                               setSignal(on)
                               sendDailySignal()
                           }))
                } footer: {
                    Text(signalExplanation()).font(.caption).foregroundColor(.secondary)
                }
            }
        }
    }
}

struct WidgetTab: View {
    @AppStorage("look") private var look = "verre"
    @AppStorage("accent") private var accent = "bleu"
    @AppStorage("compact") private var compact = false
    @AppStorage("dial") private var dial = false
    @AppStorage("showChart") private var showChart = true
    @AppStorage("showBudget") private var showBudget = true
    @AppStorage("opacity") private var opacity = 1.0
    @AppStorage("floating") private var floating = true
    @AppStorage("dock") private var dock = false
    @AppStorage("widgetSession") private var widgetSession = true
    @AppStorage("widgetWeek") private var widgetWeek = true
    @AppStorage("widgetModel") private var widgetModel = true

    var body: some View {
        SettingsTab(height: 650) {
            Section {
                Picker(tr("Apparence", "Appearance"), selection: $look) {
                    Text(liquidGlass ? "Liquid Glass" : tr("Verre dépoli", "Frosted glass")).tag("verre")
                    Text(tr("Bleu nuit", "Night blue")).tag("nuit")
                }
                Picker(tr("Couleur des barres", "Bar color"), selection: $accent) {
                    ForEach(accentChoices(), id: \.key) { choice in Text(choice.name).tag(choice.key) }
                }
                Slider(value: $opacity, in: 0.3...1) { Text(tr("Opacité", "Opacity")) }
                Toggle(tr("Toujours au premier plan", "Always on top"), isOn: $floating)
                Toggle(tr("Retrouver le widget avec ⌘Tab", "Find the widget with ⌘Tab"), isOn: $dock)
            } footer: {
                Text(tr("L'icône de la jauge s'affiche alors dans le Dock. ⌥⌘J ramène aussi le widget devant quand une fenêtre le cache.",
                        "The gauge icon then shows in the Dock. ⌥⌘J also brings the widget back when a window hides it."))
                    .font(.caption).foregroundColor(.secondary)
            }
            Section {
                Toggle(tr("Affichage compact", "Compact layout"), isOn: $compact)
                Toggle(tr("Cadrans à aiguille au lieu des barres", "Needle dials instead of bars"), isOn: $dial).disabled(compact)
                Toggle(tr("Courbe de la semaine", "This week's curve"), isOn: $showChart).disabled(compact)
                Toggle(tr("Budget du jour", "Today's budget"), isOn: $showBudget).disabled(compact)
            }
            Section(tr("Jauges affichées", "Gauges shown")) {
                Toggle(tr("Session de 5 h", "5-hour session"), isOn: $widgetSession)
                Toggle(tr("Semaine, tous modèles", "Week, all models"), isOn: $widgetWeek)
                Toggle(tr("Semaine par modèle (Opus…)", "Week per model (Opus…)"), isOn: $widgetModel)
            }
        }
    }
}

struct MenuBarTab: View {
    @AppStorage("iconStyle") private var iconStyle = "jauges"
    @AppStorage("menuSession") private var menuSession = true
    @AppStorage("menuWeek") private var menuWeek = true
    @AppStorage("colorIcon") private var colorIcon = false
    @AppStorage("popover") private var popover = false
    @AppStorage("menuColor") private var menuColor = "auto"
    @AppStorage("menuColorHex") private var menuColorHex = "#CC6644"

    /// La couleur personnalisée, gardée en « #RRGGBB ».
    private var custom: Binding<Color> {
        Binding(get: { Color(nsColor: hexColor(menuColorHex) ?? .systemBlue) },
                set: { menuColorHex = hexString(NSColor($0)) })
    }

    var body: some View {
        SettingsTab(height: menuColor == "perso" ? 410 : 380) {
            Section {
                Picker(tr("Style de l'icône", "Icon style"), selection: $iconStyle) {
                    Text(tr("Jauges", "Gauges")).tag("jauges")
                    Text(tr("Anneaux", "Rings")).tag("anneaux")
                    Text(tr("Texte", "Text")).tag("texte")
                }
                Toggle(tr("Session de 5 h", "5-hour session"), isOn: $menuSession)
                Toggle(tr("Semaine", "Week"), isOn: $menuWeek)
                Picker(tr("Couleur", "Color"), selection: $menuColor) {
                    ForEach(menuColorChoices(), id: \.key) { choice in Text(choice.name).tag(choice.key) }
                }
                if menuColor == "perso" {
                    ColorPicker(tr("Couleur personnalisée", "Custom color"), selection: custom, supportsOpacity: false)
                }
                Toggle(tr("Jauges en orange puis en rouge aux seuils d'alerte", "Gauges turn orange then red at the alert thresholds"), isOn: $colorIcon)
            } footer: {
                Text(tr("« Automatique » suit la barre des menus, en noir ou en blanc. Les couleurs d'alerte passent devant la couleur choisie.",
                        "\"Automatic\" follows the menu bar, in black or white. Alert colors take over the chosen color."))
                    .font(.caption).foregroundColor(.secondary)
            }
            Section {
                Toggle(tr("Un clic sur l'icône ouvre le widget juste en dessous", "Clicking the icon opens the widget right below"), isOn: $popover)
            } footer: {
                Text(tr("Avec cette option, le menu s'ouvre d'un clic droit.", "With this option, right-click to open the menu."))
                    .font(.caption).foregroundColor(.secondary)
            }
        }
    }
}

struct AlertsTab: View {
    @AppStorage("alerts") private var alerts = true
    @AppStorage("alertLow") private var alertLow = 80
    @AppStorage("alertHigh") private var alertHigh = 95
    @AppStorage("resetAlerts") private var resetAlerts = true
    @AppStorage("quiet") private var quiet = false
    @AppStorage("quietFrom") private var quietFrom = 22
    @AppStorage("quietTo") private var quietTo = 8

    private var hours: some View {
        ForEach(0..<24, id: \.self) { h in Text(tr("\(h) h", "\(h):00")).tag(h) }
    }

    var body: some View {
        SettingsTab(height: 460) {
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
            } footer: {
                Text(tr("La barre passe aussi en rouge à partir de la première alerte.", "The bar also turns red from the first alert."))
                    .font(.caption).foregroundColor(.secondary)
            }
            Section {
                Toggle(tr("Pas d'alerte la nuit", "No alerts at night"), isOn: $quiet)
                    .disabled(!alerts)
                if quiet {
                    Picker(tr("De", "From"), selection: $quietFrom) { hours }
                    Picker(tr("À", "To"), selection: $quietTo) { hours }
                }
            } footer: {
                Text(tr("Une alerte tombée pendant la nuit arrive au réveil.", "An alert due during the night arrives in the morning."))
                    .font(.caption).foregroundColor(.secondary)
            }
        }
    }
}

struct AccountsTab: View {
    var body: some View {
        SettingsTab(height: 260) { AccountsSection() }
    }
}

struct HistoryTab: View {
    @AppStorage("claudeDir") private var claudeDir = ""
    /// Lu à chaque affichage. Pas de propriété State : avec les Command Line Tools utilisés par Homebrew,
    /// les macros de SwiftUI n'ont pas leur plugin et la compilation échoue.
    private var weeks: [[Double]] {
        (UserDefaults.standard.array(forKey: scopedKey("weeks", dir: claudeDir)) as? [[Double]] ?? []).filter { $0.count == 2 }
    }

    var body: some View {
        SettingsTab(height: 420) {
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
            }
            Section {
                LabeledContent(tr("Exporter en CSV", "Export as CSV")) {
                    HStack {
                        Button(tr("Semaines", "Weeks")) { exportWeeks() }.disabled(weeks.isEmpty)
                        Button(tr("Relevés (8 jours)", "Readings (8 days)")) { exportReadings() }
                    }
                }
            }
        }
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
