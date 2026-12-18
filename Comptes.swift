import AppKit
import SwiftUI

// MARK: - Comptes

// Un compte = un dossier de configuration de Claude Code (variable CLAUDE_CONFIG_DIR).
// Chaque dossier a sa propre connexion : https://code.claude.com/docs/en/authentication

/// Dossier suivi : vide pour celui par défaut (~/.claude).
var claudeConfigDir: String { UserDefaults.standard.string(forKey: "claudeDir") ?? "" }

/// Clé propre à un compte : relevés, semaines et e-mail ne se mélangent pas d'un compte à l'autre.
/// Le compte par défaut garde les clés d'avant, pour ne rien perdre en passant à cette version.
func scopedKey(_ key: String, dir: String = claudeConfigDir) -> String {
    dir.isEmpty ? key : key + "@" + dir
}

/// Comptes proposés : le dossier par défaut, les dossiers ~/.claude-… de Claude Code trouvés, et ceux ajoutés à la main.
func knownConfigDirs() -> [String] {
    let fm = FileManager.default
    let home = fm.homeDirectoryForCurrentUser
    let found = ((try? fm.contentsOfDirectory(atPath: home.path)) ?? [])
        .filter { $0.hasPrefix(".claude-") || $0.hasPrefix(".claude_") }
        .map { home.appendingPathComponent($0).path }
        .filter { fm.fileExists(atPath: $0 + "/.claude.json") || fm.fileExists(atPath: $0 + "/settings.json") }
    let added = UserDefaults.standard.stringArray(forKey: "claudeDirs") ?? []
    var dirs = Array(Set(found + added)).sorted()
    let current = claudeConfigDir
    if !current.isEmpty, !dirs.contains(current) { dirs.append(current) }
    return [""] + dirs
}

/// Nom affiché d'un compte : son e-mail s'il a déjà été lu, sinon son dossier.
func accountName(_ dir: String) -> String {
    let path = dir.isEmpty ? "~/.claude" : (dir as NSString).abbreviatingWithTildeInPath
    guard let email = UserDefaults.standard.string(forKey: scopedKey("account", dir: dir)) else { return path }
    return email + " (" + path + ")"
}

/// Ajoute un dossier de configuration choisi dans le Finder, et le suit.
@MainActor
func addConfigDir() {
    let panel = NSOpenPanel()
    panel.canChooseDirectories = true
    panel.canChooseFiles = false
    panel.showsHiddenFiles = true
    panel.directoryURL = FileManager.default.homeDirectoryForCurrentUser
    panel.message = tr("Choisis le dossier donné à CLAUDE_CONFIG_DIR pour ce compte.", "Choose the folder given to CLAUDE_CONFIG_DIR for this account.")
    guard panel.runModal() == .OK, let url = panel.url else { return }
    let store = UserDefaults.standard
    store.set(Array(Set((store.stringArray(forKey: "claudeDirs") ?? []) + [url.path])), forKey: "claudeDirs")
    store.set(url.path, forKey: "claudeDir")
}

/// Section « Comptes » des Réglages.
struct AccountsSection: View {
    @AppStorage("claudeDir") private var claudeDir = ""

    var body: some View {
        Section {
            Picker(tr("Compte suivi", "Tracked account"), selection: $claudeDir) {
                ForEach(knownConfigDirs(), id: \.self) { dir in Text(accountName(dir)).tag(dir) }
            }
            Button(tr("Ajouter un dossier de configuration…", "Add a configuration folder…")) { addConfigDir() }
        } header: {
            Text(tr("Comptes", "Accounts"))
        } footer: {
            Text(tr("Un compte par dossier de configuration de Claude Code. Pour en créer un : CLAUDE_CONFIG_DIR=~/.claude-travail claude, puis /login. Les dossiers ~/.claude-… sont trouvés tout seuls.",
                    "One account per Claude Code configuration folder. To create one: CLAUDE_CONFIG_DIR=~/.claude-work claude, then /login. ~/.claude-… folders are found automatically."))
                .font(.caption).foregroundColor(.secondary)
        }
    }
}
