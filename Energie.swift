import AppKit
import IOKit.ps

// MARK: - Économie d'énergie

// Chaque lecture lance Claude Code, un programme lourd à démarrer : on lit moins souvent quand personne ne regarde
// la jauge ou quand le Mac doit ménager sa batterie. Réglages > Général > « Économiser l'énergie ».

/// Sans clavier ni souris depuis ce délai, on considère que personne ne regarde la jauge.
let idleAfter: TimeInterval = 10 * 60

/// Combien de fois la fréquence choisie est espacée : ×2 sur batterie, ×3 en mode Économie d'énergie,
/// et encore ×2 quand le Mac n'est pas utilisé. 1 si l'option est coupée.
func energyFactor(saving: Bool, onBattery: Bool, lowPower: Bool, idle: Bool) -> Int {
    guard saving else { return 1 }
    return (lowPower ? 3 : (onBattery ? 2 : 1)) * (idle ? 2 : 1)
}

/// Facteur appliqué en ce moment, calculé à chaque réveil du minuteur. 1 au lancement.
var currentEnergyFactor = 1
/// Le Mac était-il inutilisé au dernier réveil du minuteur ? Dès qu'il resert, on relit sans attendre.
var idleAtLastTick = false

/// Le Mac tourne-t-il sur sa batterie ?
func runningOnBattery() -> Bool {
    guard let type = IOPSGetProvidingPowerSourceType(nil) else { return false }
    return (type.takeUnretainedValue() as String) == kIOPMBatteryPowerKey
}

/// Secondes depuis le dernier geste au clavier, à la souris ou au trackpad.
func secondsSinceLastInput() -> TimeInterval {
    guard let any = CGEventType(rawValue: ~0) else { return 0 }
    return CGEventSource.secondsSinceLastEventType(.combinedSessionState, eventType: any)
}

/// Facteur du moment, d'après les réglages, l'alimentation et l'activité.
func measureEnergyFactor() -> Int {
    let saving = UserDefaults.standard.bool(forKey: "saveEnergy")
    idleAtLastTick = saving && secondsSinceLastInput() > idleAfter
    return energyFactor(saving: saving, onBattery: runningOnBattery(),
                        lowPower: ProcessInfo.processInfo.isLowPowerModeEnabled, idle: idleAtLastTick)
}

/// Le minuteur sonne à la fréquence choisie : faut-il lire maintenant ? Oui si le dernier relevé date
/// d'au moins la fréquence espacée (à une minute près, le minuteur n'étant pas exact).
func readingDue(lastReading: Date?, now: Date, minutes: Int, factor: Int) -> Bool {
    guard let last = lastReading else { return true }
    return now.timeIntervalSince(last) >= Double(minutes * factor - 1) * 60
}

/// Tests de --selftest pour ce fichier.
func energySelfTest(now: Date) -> Bool {
    let nine = now.addingTimeInterval(-9 * 60)
    return energyFactor(saving: true, onBattery: false, lowPower: false, idle: false) == 1
        && energyFactor(saving: true, onBattery: true, lowPower: false, idle: false) == 2
        && energyFactor(saving: true, onBattery: true, lowPower: true, idle: true) == 6
        && energyFactor(saving: false, onBattery: true, lowPower: true, idle: true) == 1
        && readingDue(lastReading: nil, now: now, minutes: 5, factor: 2)
        && readingDue(lastReading: nine, now: now, minutes: 5, factor: 2)
        && !readingDue(lastReading: nine, now: now, minutes: 5, factor: 3)
        && !readingDue(lastReading: now.addingTimeInterval(-60), now: now, minutes: 5, factor: 1)
}
