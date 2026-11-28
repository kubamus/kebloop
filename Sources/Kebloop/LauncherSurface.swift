import AppKit

@MainActor
final class LauncherSurface {
    private let radius: CGFloat
    private let content: NSView
    private var isTranslucent: Bool?

    init(radius: CGFloat, content: NSView) {
        self.radius = radius
        self.content = content
    }

    func configure(in panel: NSWindow, translucent: Bool) {
        guard isTranslucent != translucent else { return }
        isTranslucent = translucent

        if #available(macOS 26, *), let previousGlass = panel.contentView as? NSGlassEffectView {
            previousGlass.contentView = nil
        }
        content.removeFromSuperview()

        if #available(macOS 26, *), translucent {
            let glass = NSGlassEffectView(frame: panel.contentLayoutRect)
            // Let AppKit filter the desktop behind the text and draw the glass edge.
            glass.style = .regular
            glass.cornerRadius = radius
            if #available(macOS 27, *) { glass.effectIsInteractive = true }
            glass.contentView = content
            // The glass draws its own rim. A window shadow can outline its rectangular backing.
            install(glass, in: panel, hasWindowShadow: false)
            return
        }

        let surface: NSView
        if translucent {
            let material = NSVisualEffectView()
            material.material = .popover
            material.blendingMode = .behindWindow
            material.state = .active
            surface = material
        } else {
            let box = NSBox()
            box.boxType = .custom
            box.borderWidth = 0
            box.fillColor = .windowBackgroundColor
            surface = box
        }
        install(surface, in: panel, hasWindowShadow: true)
        content.frame = surface.bounds
        content.autoresizingMask = [.width, .height]
        surface.addSubview(content)
    }

    private func install(_ surface: NSView, in panel: NSWindow, hasWindowShadow: Bool) {
        surface.wantsLayer = true
        surface.layer?.cornerRadius = radius
        surface.layer?.cornerCurve = .continuous
        surface.layer?.masksToBounds = true
        panel.hasShadow = hasWindowShadow
        panel.contentView = surface
        panel.invalidateShadow()
    }
}

final class LauncherActionCapsule: NSStackView {
    override var wantsUpdateLayer: Bool { true }

    override func viewDidChangeEffectiveAppearance() {
        super.viewDidChangeEffectiveAppearance()
        needsDisplay = true
    }

    override func updateLayer() {
        let dark = effectiveAppearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
        let ink = dark ? NSColor.white : NSColor.black
        layer?.backgroundColor = ink.withAlphaComponent(dark ? 0.10 : 0.055).cgColor
        layer?.borderColor = ink.withAlphaComponent(0.16).cgColor
        layer?.borderWidth = 1
    }
}
