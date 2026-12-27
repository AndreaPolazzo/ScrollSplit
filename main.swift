import AppKit
import ServiceManagement

private let italian = Locale.preferredLanguages.first?.hasPrefix("it") ?? false
private func t(_ en: String, _ it: String) -> String { italian ? it : en }

final class AppDelegate: NSObject, NSApplicationDelegate, NSMenuDelegate {
    private let statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
    private let defaults = UserDefaults.standard
    private var tap: CFMachPort?
    private var permissionTimer: Timer?

    private var enabled: Bool {
        get { defaults.object(forKey: "enabled") as? Bool ?? true }
        set { defaults.set(newValue, forKey: "enabled") }
    }

    /// "Scorrimento naturale" nelle Impostazioni di Sistema (attivo se mai toccato).
    private var systemNaturalScroll: Bool {
        defaults.object(forKey: "com.apple.swipescrolldirection") as? Bool ?? true
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        let menu = NSMenu()
        menu.delegate = self
        statusItem.menu = menu
        updateIcon()

        let prompt = kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String
        _ = AXIsProcessTrustedWithOptions([prompt: true] as CFDictionary)
        startTap()
        if tap == nil { waitForPermission() }
    }

    // MARK: - Scroll

    private func waitForPermission() {
        permissionTimer?.invalidate()
        permissionTimer = Timer.scheduledTimer(withTimeInterval: 2, repeats: true) { [weak self] timer in
            guard let self = self else { return }
            self.startTap()
            if self.tap != nil { timer.invalidate() }
        }
    }

    private func startTap() {
        guard tap == nil, AXIsProcessTrusted() else { return }

        let callback: CGEventTapCallBack = { _, type, event, info in
            if let info = info {
                Unmanaged<AppDelegate>.fromOpaque(info).takeUnretainedValue().handle(type, event)
            }
            return Unmanaged.passUnretained(event)
        }
        guard let newTap = CGEvent.tapCreate(
            tap: .cgSessionEventTap,
            place: .headInsertEventTap,
            options: .defaultTap,
            eventsOfInterest: CGEventMask(1) << CGEventType.scrollWheel.rawValue,
            callback: callback,
            userInfo: Unmanaged.passUnretained(self).toOpaque()
        ) else { return }

        let source = CFMachPortCreateRunLoopSource(kCFAllocatorDefault, newTap, 0)
        CFRunLoopAddSource(CFRunLoopGetMain(), source, .commonModes)
        CGEvent.tapEnable(tap: newTap, enable: true)
        tap = newTap
        updateIcon()
    }

    private func handle(_ type: CGEventType, _ event: CGEvent) {
        // macOS puo' sospendere il tap (es. dopo lo stop): lo riattiviamo.
        if type == .tapDisabledByTimeout || type == .tapDisabledByUserInput {
            if let tap = tap, AXIsProcessTrusted() { CGEvent.tapEnable(tap: tap, enable: true) }
            return
        }
        guard type == .scrollWheel, enabled, systemNaturalScroll, isMouseWheel(event) else { return }
        invert(event, .scrollWheelEventDeltaAxis1, .scrollWheelEventPointDeltaAxis1, .scrollWheelEventFixedPtDeltaAxis1)
        invert(event, .scrollWheelEventDeltaAxis2, .scrollWheelEventPointDeltaAxis2, .scrollWheelEventFixedPtDeltaAxis2)
    }

    /// Una rotella va a scatti, oppure (con driver tipo Logitech) e' continua ma senza fasi.
    /// Trackpad e Magic Mouse hanno sempre una fase del gesto o di inerzia.
    private func isMouseWheel(_ event: CGEvent) -> Bool {
        if event.getIntegerValueField(.scrollWheelEventIsContinuous) == 0 { return true }
        return event.getIntegerValueField(.scrollWheelEventScrollPhase) == 0
            && event.getIntegerValueField(.scrollWheelEventMomentumPhase) == 0
    }

    private func invert(_ event: CGEvent, _ line: CGEventField, _ point: CGEventField, _ fixed: CGEventField) {
        // Prima si leggono tutti: scrivere "line" fa ricalcolare a macOS gli altri due.
        let l = event.getIntegerValueField(line)
        let p = event.getIntegerValueField(point)
        let f = event.getDoubleValueField(fixed)
        event.setIntegerValueField(line, value: -l)
        event.setIntegerValueField(point, value: -p)
        event.setDoubleValueField(fixed, value: -f)
    }

    // MARK: - Menu

    private func updateIcon() {
        let image = NSImage(systemSymbolName: "computermouse", accessibilityDescription: "ScrollSplit")
        image?.isTemplate = true
        statusItem.button?.image = image
        statusItem.button?.appearsDisabled = !(enabled && tap != nil)
    }

    func menuNeedsUpdate(_ menu: NSMenu) {
        menu.removeAllItems()

        if !AXIsProcessTrusted() {
            add(menu, t("⚠️ Grant Accessibility permission…", "⚠️ Concedi il permesso Accessibilità…"), #selector(openAccessibility))
            menu.addItem(.separator())
        } else if !systemNaturalScroll {
            add(menu, t("⚠️ Turn “Natural scrolling” back on…", "⚠️ Riattiva “Scorrimento naturale”…"), #selector(openTrackpad))
            menu.addItem(.separator())
        }

        add(menu, t("Reverse mouse wheel", "Inverti rotella del mouse"), #selector(toggleEnabled)).state = enabled ? .on : .off
        add(menu, t("Launch at login", "Apri al login"), #selector(toggleLogin)).state =
            SMAppService.mainApp.status == .enabled ? .on : .off
        menu.addItem(.separator())
        add(menu, t("Quit", "Esci"), #selector(quit), key: "q")
    }

    @discardableResult
    private func add(_ menu: NSMenu, _ title: String, _ action: Selector, key: String = "") -> NSMenuItem {
        let item = NSMenuItem(title: title, action: action, keyEquivalent: key)
        item.target = self
        menu.addItem(item)
        return item
    }

    @objc private func toggleEnabled() {
        enabled.toggle()
        updateIcon()
    }

    @objc private func toggleLogin() {
        do {
            if SMAppService.mainApp.status == .enabled {
                try SMAppService.mainApp.unregister()
            } else {
                try SMAppService.mainApp.register()
            }
        } catch {
            NSApp.activate(ignoringOtherApps: true)
            NSAlert(error: error).runModal()
        }
    }

    @objc private func openAccessibility() {
        open("x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility")
    }

    @objc private func openTrackpad() {
        open("x-apple.systempreferences:com.apple.Trackpad-Settings.extension")
    }

    private func open(_ string: String) {
        if let url = URL(string: string) { NSWorkspace.shared.open(url) }
    }

    @objc private func quit() { NSApp.terminate(nil) }
}

let app = NSApplication.shared
let delegate = AppDelegate()
app.delegate = delegate
app.setActivationPolicy(.accessory)
app.run()
