import AppKit
import Carbon
import SwiftUI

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

    var body: some View {
        Form {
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
                Slider(value: $opacity, in: 0.3...1) { Text(tr("Opacité", "Opacity")) }
                Toggle(tr("Toujours au premier plan", "Always on top"), isOn: $floating)
            }
            Section(tr("Jauges du widget", "Widget gauges")) {
                Toggle(tr("Session de 5 h", "5-hour session"), isOn: $widgetSession)
                Toggle(tr("Semaine, tous modèles", "Week, all models"), isOn: $widgetWeek)
                Toggle(tr("Semaine par modèle (Opus…)", "Week per model (Opus…)"), isOn: $widgetModel)
            }
            Section(tr("Barre des menus", "Menu bar")) {
                Picker(tr("Style de l'icône", "Icon style"), selection: $iconStyle) {
                    Text(tr("Jauges", "Gauges")).tag("jauges")
                    Text(tr("Anneaux", "Rings")).tag("anneaux")
                    Text(tr("Texte", "Text")).tag("texte")
                }
                Toggle(tr("Session de 5 h", "5-hour session"), isOn: $menuSession)
                Toggle(tr("Semaine", "Week"), isOn: $menuWeek)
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
            } header: {
                Text(tr("Alertes", "Alerts"))
            } footer: {
                Text(tr("La barre passe aussi en rouge à partir de la première alerte.", "The bar also turns red from the first alert."))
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
        }
        .formStyle(.grouped)
        // Le formulaire défile : la fenêtre tient sur un petit écran (MacBook 13 pouces).
        .frame(width: 440)
        .frame(minHeight: 280, idealHeight: 660)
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
