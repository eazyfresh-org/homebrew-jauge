import AppKit

// MARK: - Lecture via Claude Code

// Commandes locales : aucun appel de modèle, et l'app ne lit jamais le jeton de connexion.
// JAUGE_CLAUDE : chemin trouvé lors d'une lecture précédente, pour éviter d'ouvrir un shell de connexion à chaque fois.
let findClaude = #"""
C="${JAUGE_CLAUDE:-}"
[ -x "$C" ] || C=""
if [ -z "$C" ]; then
  for p in "$HOME/.local/bin/claude" /opt/homebrew/bin/claude /usr/local/bin/claude "$HOME/.claude/local/claude"; do
    [ -x "$p" ] && C="$p" && break
  done
  [ -z "$C" ] && C=$(/bin/zsh -lic 'whence -p claude' </dev/null 2>/dev/null | tail -n 1)
fi
[ -x "$C" ] || { echo NOCLI; exit 0; }
export PATH="$(dirname "$C"):/opt/homebrew/bin:/usr/local/bin:$PATH"
cd "${TMPDIR:-/tmp}"

"""#
let accountCommand = findClaude + #"exec "$C" auth status"#
let usageCommand = findClaude + #"""
echo "CLAUDE=$C"
exec "$C" -p "/usage" --output-format json --no-session-persistence --setting-sources user --strict-mcp-config --settings '{"disableAllHooks":true}'
"""#

/// Chemin de Claude Code trouvé par la dernière lecture.
var claudePath: String?

/// Lance une commande et rend sa sortie. Au-delà du délai, elle est arrêtée.
func run(_ command: String, timeout seconds: Double) throws -> String {
    let process = Process()
    process.executableURL = URL(fileURLWithPath: "/bin/sh")
    process.arguments = ["-c", command]
    var env = ProcessInfo.processInfo.environment
    if let path = claudePath { env["JAUGE_CLAUDE"] = path }
    if !claudeConfigDir.isEmpty { env["CLAUDE_CONFIG_DIR"] = claudeConfigDir }
    process.environment = env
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
        return .fail(tr("Lecture impossible : ", "Can't read usage: ") + error.localizedDescription, nil)
    }
    if output.hasPrefix("NOCLI") {
        return .fail(tr("Claude Code est introuvable sur ce Mac.", "Claude Code isn't on this Mac."), .noCLI)
    }
    var lines = output.components(separatedBy: "\n")
    if let first = lines.first, first.hasPrefix("CLAUDE=") {
        let path = String(first.dropFirst(7))
        claudePath = path.isEmpty ? nil : path
        lines.removeFirst()
    }
    var text = lines.joined(separator: "\n")
    for line in lines where line.hasPrefix("{") {
        if let json = try? JSONSerialization.jsonObject(with: Data(line.utf8)) as? [String: Any],
           let result = json["result"] as? String { text = result }
    }
    let limits = parseUsage(text, now: Date())
    if !limits.isEmpty { return .ok(limits) }
    if text.contains("Estimated cost") {
        return .fail(tr("Claude Code ne renvoie pas de limites : il utilise sans doute une clé API. Connecte-le à ton abonnement Claude.",
                        "Claude Code returned no limits: it probably uses an API key. Sign it in to your Claude subscription."), .noLimits)
    }
    if looksLikeLoginProblem(text) {
        return .fail(tr("Claude Code n'est pas connecté, ou sa connexion a expiré.", "Claude Code isn't signed in, or its sign-in expired."), .login)
    }
    let detail = text.trimmingCharacters(in: .whitespacesAndNewlines)
    return .fail(tr("Lecture impossible : ", "Can't read usage: ")
                 + (detail.isEmpty ? tr("aucune réponse de Claude Code", "no answer from Claude Code") : String(detail.prefix(160))), nil)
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
