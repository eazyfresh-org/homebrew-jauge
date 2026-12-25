import AppKit
import SwiftUI
import UserNotifications

// MARK: - Accueil et solutions

/// Texte du bouton qui règle un problème.
func fixLabel(_ p: Problem) -> String {
    switch p {
    case .noCLI: return tr("Installer Claude Code", "Install Claude Code")
    case .login, .noLimits: return tr("Se connecter", "Sign in")
    }
}

func shellQuote(_ s: String) -> String { "'" + s.replacingOccurrences(of: "'", with: "'\\''") + "'" }

/// Règle un problème : la page d'installation de Claude Code, ou une connexion dans le Terminal.
@MainActor
func fix(_ p: Problem) {
    switch p {
    case .noCLI:
        if let url = URL(string: "https://code.claude.com/docs/en/setup") { NSWorkspace.shared.open(url) }
    case .login, .noLimits:
        openLoginInTerminal()
    }
}

/// Ouvre le Terminal sur `claude auth login`, pour le compte suivi. Un fichier .command suffit : aucune autorisation demandée.
@MainActor
func openLoginInTerminal() {
    var script = "#!/bin/zsh -l\n"
    if !claudeConfigDir.isEmpty { script += "export CLAUDE_CONFIG_DIR=" + shellQuote(claudeConfigDir) + "\n" }
    script += "echo \"" + tr("Connexion de Claude Code pour Jauge Conso…", "Signing Claude Code in for Jauge Conso…") + "\"\n"
    script += (claudePath.map(shellQuote) ?? "claude") + " auth login\n"
    script += "echo; echo \"" + tr("C'est fait : tu peux fermer cette fenêtre, la jauge s'actualise toute seule.",
                                   "Done: you can close this window, the gauge refreshes by itself.") + "\"\n"
    let url = FileManager.default.temporaryDirectory.appendingPathComponent("jauge-conso-login.command")
    do {
        try script.write(to: url, atomically: true, encoding: .utf8)
        try FileManager.default.setAttributes([.posixPermissions: 0o700], ofItemAtPath: url.path)
        NSWorkspace.shared.open(url)
    } catch {
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString("claude auth login", forType: .string)
    }
}

/// Réglages Système > Notifications, à la ligne de l'app.
@MainActor
func openNotificationSettings() {
    let id = Bundle.main.bundleIdentifier ?? "local.jauge-conso"
    if let url = URL(string: "x-apple.systempreferences:com.apple.Notifications-Settings.extension?id=" + id) {
        NSWorkspace.shared.open(url)
    }
}

/// Une étape de la vérification : réussie, ratée (avec sa solution) ou en cours.
struct SetupRow: View {
    var ok: Bool?
    var title: String
    var detail: String
    var action: String?
    var run: () -> Void = {}

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            Group {
                if let ok = ok {
                    Image(systemName: ok ? "checkmark.circle.fill" : "exclamationmark.circle.fill")
                        .foregroundColor(ok ? .green : .orange)
                } else {
                    ProgressView().controlSize(.small)
                }
            }
            .font(.system(size: 18))
            .frame(width: 22)
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.system(size: 13, weight: .semibold))
                Text(detail).font(.system(size: 12)).foregroundColor(.secondary).fixedSize(horizontal: false, vertical: true)
            }
            Spacer()
            if ok == false, let action = action {
                Button(action, action: run)
            }
        }
    }
}

/// Fenêtre d'accueil : vérifie Claude Code, la connexion et les notifications, et propose la solution de chaque problème.
struct WelcomeView: View {
    @ObservedObject var model: Model
    var recheck: () -> Void
    var done: () -> Void
    /// Signal anonyme, désactivé tant qu'on ne coche pas.
    @AppStorage("signal") var signal = false

    private var cliOK: Bool? {
        if model.problem == .noCLI { return false }
        return model.updated != nil || model.problem != nil ? true : nil
    }
    private var loginOK: Bool? {
        switch model.problem {
        case .login?, .noLimits?: return false
        case .noCLI?: return nil
        case nil: return model.updated != nil && model.message == nil ? true : (model.busy ? nil : false)
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            HStack(spacing: 14) {
                Image(nsImage: NSApp.applicationIconImage).resizable().frame(width: 56, height: 56)
                VStack(alignment: .leading, spacing: 4) {
                    Text(tr("Bienvenue dans Jauge Conso", "Welcome to Jauge Conso")).font(.system(size: 20, weight: .bold))
                    Text(tr("Ta conso Claude dans la barre des menus. Trois vérifications, et c'est prêt.",
                            "Your Claude usage in the menu bar. Three checks, and you're set."))
                        .foregroundColor(.secondary)
                }
            }
            SetupRow(ok: cliOK, title: tr("Claude Code est installé", "Claude Code is installed"),
                     detail: tr("La jauge lit ta conso avec Claude Code, sur ce Mac.", "The gauge reads your usage through Claude Code, on this Mac."),
                     action: fixLabel(.noCLI)) { fix(.noCLI) }
            SetupRow(ok: loginOK, title: tr("Il est connecté à ton abonnement", "It's signed in to your subscription"),
                     detail: UserDefaults.standard.string(forKey: scopedKey("account"))
                        ?? tr("Avec ton compte Claude (Pro, Max…), pas une clé API.", "With your Claude account (Pro, Max…), not an API key."),
                     action: fixLabel(.login)) { fix(.login) }
            SetupRow(ok: model.notificationsOK, title: tr("Les notifications sont autorisées", "Notifications are allowed"),
                     detail: tr("Pour être prévenu avant la limite.", "To be warned before the limit."),
                     action: tr("Autoriser", "Allow")) { openNotificationSettings() }
            if signalAvailable {
                Toggle(isOn: $signal) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(tr("Envoyer un signal anonyme par jour", "Send an anonymous daily signal")).font(.system(size: 13, weight: .semibold))
                        Text(signalExplanation()).font(.system(size: 12)).foregroundColor(.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
            }
            if let message = model.message, model.problem == nil, !model.busy {
                Text(message).font(.system(size: 12)).foregroundColor(.secondary).fixedSize(horizontal: false, vertical: true)
            }
            HStack {
                Button(tr("Vérifier à nouveau", "Check again"), action: recheck).disabled(model.busy)
                Spacer()
                Button(tr("C'est parti", "Let's go"), action: done).keyboardShortcut(.defaultAction)
            }
        }
        .padding(24)
        .frame(width: 500)
    }
}

/// Lit si les notifications sont autorisées, pour la fenêtre d'accueil.
func checkNotifications(_ model: Model) {
    UNUserNotificationCenter.current().getNotificationSettings { settings in
        let ok = settings.authorizationStatus == .authorized || settings.authorizationStatus == .provisional
        DispatchQueue.main.async { model.notificationsOK = ok }
    }
}

// MARK: - Position du widget

/// Le widget aimanté aux bords de l'écran quand il en est proche, et toujours entièrement visible.
func snapped(_ frame: NSRect, in area: NSRect, margin: CGFloat = 12, reach: CGFloat = 28) -> NSRect {
    var f = frame
    if abs(f.minX - (area.minX + margin)) < reach { f.origin.x = area.minX + margin }
    if abs(f.maxX - (area.maxX - margin)) < reach { f.origin.x = area.maxX - margin - f.width }
    if abs(f.maxY - (area.maxY - margin)) < reach { f.origin.y = area.maxY - margin - f.height }
    if abs(f.minY - (area.minY + margin)) < reach { f.origin.y = area.minY + margin }
    f.origin.x = min(max(f.minX, area.minX), area.maxX - f.width)
    f.origin.y = min(max(f.minY, area.minY), area.maxY - f.height)
    return f
}

/// Écran où se trouve la plus grande partie du widget, ou aucun s'il n'en reste presque rien de visible
/// (après avoir débranché un écran, par exemple).
func screenArea(for frame: NSRect, among areas: [NSRect]) -> NSRect? {
    let best = areas.max { a, b in
        let x = a.intersection(frame), y = b.intersection(frame)
        return x.width * x.height < y.width * y.height
    }
    guard let area = best else { return nil }
    let seen = area.intersection(frame)
    return seen.width >= 80 && seen.height >= 40 ? area : nil
}

/// Le widget est-il caché par d'autres fenêtres ? Vrai s'il n'est plus visible du tout, ou si une fenêtre
/// au-dessus de lui en recouvre plus d'un quart. Seules la position et la taille des fenêtres sont lues.
func isCovered(_ window: NSWindow) -> Bool {
    guard window.isVisible else { return false }
    if !window.occlusionState.contains(.visible) { return true }
    guard let list = CGWindowListCopyWindowInfo([.optionOnScreenAboveWindow, .excludeDesktopElements],
                                                CGWindowID(window.windowNumber)) as? [[String: Any]] else { return false }
    // Les fenêtres du système comptent depuis le haut de l'écran principal.
    let top = NSScreen.screens.first?.frame.maxY ?? 0
    let f = window.frame
    let mine = CGRect(x: f.minX, y: top - f.maxY, width: f.width, height: f.height)
    return list.contains { info in
        guard (info[kCGWindowLayer as String] as? Int) == 0, (info[kCGWindowAlpha as String] as? Double ?? 1) > 0,
              let bounds = info[kCGWindowBounds as String] as? NSDictionary,
              let rect = CGRect(dictionaryRepresentation: bounds) else { return false }
        let overlap = rect.intersection(mine)
        return !overlap.isNull && overlap.width * overlap.height > mine.width * mine.height / 4
    }
}
