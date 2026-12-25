import AppKit

// MARK: - Barre des menus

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

/// Largeur d'une jauge et de son écart dans chaque style d'icône, pour colorer chacune à part.
let gaugeSlot: CGFloat = 17 + 42 + 8
let ringSlot: CGFloat = 17 + 13 + 8

/// Couleur d'alerte d'une jauge : orange au premier seuil, rouge au second, rien en dessous.
func alertColor(_ pct: Double, low: Int, high: Int) -> NSColor? {
    pct >= Double(high) ? .systemRed : pct >= Double(low) ? .systemOrange : nil
}

/// Icône colorée : les jauges en alerte prennent leur couleur, les autres celle du texte de la barre des menus.
/// Dessinée au moment de l'affichage, elle suit le thème clair ou sombre de la barre.
func coloredIcon(_ template: NSImage, slot: CGFloat, colors: [NSColor?]) -> NSImage {
    NSImage(size: template.size, flipped: false) { rect in
        template.draw(in: rect)
        NSColor.labelColor.set()
        rect.fill(using: .sourceAtop)
        for (i, color) in colors.enumerated() {
            guard let color = color else { continue }
            color.set()
            NSRect(x: CGFloat(i) * slot, y: 0, width: slot, height: rect.height).fill(using: .sourceAtop)
        }
        return true
    }
}

/// Couleurs proposées pour l'icône. « auto » garde la couleur du texte de la barre des menus.
func menuColorChoices() -> [(key: String, name: String)] {
    [("auto", tr("Automatique", "Automatic")), ("bleu", tr("Bleu", "Blue")), ("vert", tr("Vert", "Green")),
     ("violet", tr("Violet", "Purple")), ("rose", tr("Rose", "Pink")), ("orange", tr("Orange", "Orange")),
     ("jaune", tr("Jaune", "Yellow")), ("progression", tr("Progression (vert à rouge)", "Progress (green to red)")),
     ("perso", tr("Personnalisée", "Custom"))]
}

/// Couleur choisie pour l'icône, ou rien pour suivre la barre des menus.
/// Couleurs système : elles s'ajustent seules au thème clair ou sombre de la barre.
func menuColor(_ key: String, custom: String) -> NSColor? {
    switch key {
    case "bleu": return .systemBlue
    case "vert": return .systemGreen
    case "violet": return .systemPurple
    case "rose": return .systemPink
    case "orange": return .systemOrange
    case "jaune": return .systemYellow
    case "perso": return hexColor(custom)
    default: return nil
    }
}

/// « #RRGGBB » vers une couleur, ou rien si le texte n'en est pas une.
func hexColor(_ text: String) -> NSColor? {
    let hex = text.hasPrefix("#") ? String(text.dropFirst()) : text
    guard hex.count == 6, let value = UInt32(hex, radix: 16) else { return nil }
    return NSColor(srgbRed: CGFloat(value >> 16 & 0xFF) / 255, green: CGFloat(value >> 8 & 0xFF) / 255,
                   blue: CGFloat(value & 0xFF) / 255, alpha: 1)
}

/// Une couleur en « #RRGGBB ».
func hexString(_ color: NSColor) -> String {
    let c = color.usingColorSpace(.sRGB) ?? .systemBlue
    func byte(_ v: CGFloat) -> Int { Int((min(1, max(0, v)) * 255).rounded()) }
    return String(format: "#%02X%02X%02X", byte(c.redComponent), byte(c.greenComponent), byte(c.blueComponent))
}

/// Cinq paliers de progression, du vert au rouge : 0-20, 20-40, 40-60, 60-80 et 80-100 %.
let progressSteps: [(r: CGFloat, g: CGFloat, b: CGFloat)] = [
    (0.42, 0.68, 0.22), (0.72, 0.82, 0.20), (0.95, 0.74, 0.18), (0.93, 0.47, 0.18), (0.85, 0.22, 0.18)
]

/// Palier de progression d'un pourcentage, de 0 à 4.
func progressStep(_ pct: Double) -> Int { min(4, max(0, Int(pct / 20))) }

/// Couleur de progression d'une jauge selon sa conso.
func progressColor(_ pct: Double) -> NSColor {
    let c = progressSteps[progressStep(pct)]
    return NSColor(srgbRed: c.r, green: c.g, blue: c.b, alpha: 1)
}
