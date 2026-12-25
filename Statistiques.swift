import AppKit

// MARK: - Signal anonyme (sur accord seulement)

/// Adresse qui reçoit le signal quotidien. Vide : rien n'est envoyé, et l'app ne propose pas l'option.
let signalURL = "https://stats.ilyanalouani.com/jauge/ping"

/// Ce que contient le signal, en entier : un identifiant tiré au hasard pour cette installation et la version de l'app.
/// Jamais la conso, le compte ni le nom du Mac. Le serveur refuse tout autre champ.
func signalPayload(id: String, version: String) -> Data? {
    try? JSONSerialization.data(withJSONObject: ["id": id, "version": version], options: [.sortedKeys])
}

/// Un signal par jour UTC au plus, seulement si la personne l'a accepté. `last` est le dernier envoi réussi.
func signalDue(enabled: Bool, last: Date?, now: Date) -> Bool {
    guard enabled else { return false }
    guard let last = last else { return true }
    var utc = Calendar(identifier: .gregorian)
    utc.timeZone = TimeZone(identifier: "UTC") ?? utc.timeZone
    return !utc.isDate(last, inSameDayAs: now)
}

/// Session sans cookie ni cache : la requête ne porte que le corps.
private let signalSession: URLSession = {
    let config = URLSessionConfiguration.ephemeral
    config.httpCookieStorage = nil
    config.httpShouldSetCookies = false
    config.urlCache = nil
    config.timeoutIntervalForRequest = 10
    return URLSession(configuration: config)
}()

/// L'option existe-t-elle dans cette version ?
var signalAvailable: Bool { !signalURL.isEmpty }

/// Active ou coupe le signal. Le couper efface l'identifiant : en le réactivant, l'installation en reçoit un nouveau.
func setSignal(_ on: Bool, store: UserDefaults = .standard) {
    store.set(true, forKey: "signalAsked")
    store.set(on, forKey: "signal")
    if !on {
        store.removeObject(forKey: "signalID")
        store.removeObject(forKey: "lastSignal")
    }
}

/// Envoie le signal du jour s'il est dû. Seule une réponse 204 compte comme envoyée : sinon, on réessaie
/// à la prochaine actualisation, sans jamais insister plus d'une fois par actualisation.
func sendDailySignal(store: UserDefaults = .standard) {
    guard signalAvailable, let url = URL(string: signalURL),
          signalDue(enabled: store.bool(forKey: "signal"), last: store.object(forKey: "lastSignal") as? Date, now: Date())
    else { return }
    let id = store.string(forKey: "signalID") ?? UUID().uuidString.lowercased()
    store.set(id, forKey: "signalID")
    guard let body = signalPayload(id: id, version: appVersion) else { return }
    var request = URLRequest(url: url, timeoutInterval: 10)
    request.httpMethod = "POST"
    request.httpShouldHandleCookies = false
    request.setValue("application/json", forHTTPHeaderField: "Content-Type")
    request.httpBody = body
    signalSession.dataTask(with: request) { _, response, _ in
        guard (response as? HTTPURLResponse)?.statusCode == 204 else { return }
        DispatchQueue.main.async {
            // Accord retiré pendant l'envoi : on ne garde rien.
            if store.bool(forKey: "signal") { store.set(Date(), forKey: "lastSignal") }
        }
    }.resume()
}

/// Texte de l'accord, le même partout où on le demande.
func signalExplanation() -> String {
    tr("Une fois par jour, la jauge envoie un identifiant tiré au hasard et son numéro de version, pour savoir combien de personnes l'utilisent. "
       + "Jamais ta conso, ton compte ni le nom de ton Mac. Tu peux l'arrêter à tout moment dans les Réglages.",
       "Once a day, the gauge sends a random identifier and its version number, to know how many people use it. "
       + "Never your usage, your account or your Mac's name. You can stop it anytime in Settings.")
}

/// Demande une seule fois, aux personnes qui ont déjà la jauge. Rien n'est envoyé sans un « oui ».
@MainActor
func askForSignal(store: UserDefaults = .standard) {
    guard signalAvailable, !store.bool(forKey: "signalAsked") else { return }
    let alert = NSAlert()
    alert.messageText = tr("Aider à savoir combien de personnes utilisent Jauge Conso ?", "Help count how many people use Jauge Conso?")
    alert.informativeText = signalExplanation()
    alert.addButton(withTitle: tr("Envoyer le signal", "Send the signal"))
    alert.addButton(withTitle: tr("Non merci", "No thanks"))
    NSApp.activate(ignoringOtherApps: true)
    setSignal(alert.runModal() == .alertFirstButtonReturn, store: store)
    sendDailySignal(store: store)
}
