import AppKit
import ServiceManagement

struct Photo: Decodable {
    let dataUri: String
    let lat, lng: Double
    let attribution: String?
    struct Place: Decodable { let country: String? }
    let geocode: Place?
}

@MainActor
final class EarthView: NSObject, NSApplicationDelegate {
    let defaults = UserDefaults.standard
    let files = FileManager.default
    let menu = NSMenu()
    lazy var bar = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
    lazy var folder = files.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        .appendingPathComponent("com.joshmoto.earthview", isDirectory: true)
    var ids = [String]()
    var timer: Timer?
    var busy = false
    var message = ""
    var current: URL? {
        guard let id = defaults.string(forKey: "photo") else { return nil }
        return folder.appendingPathComponent("Earth-\(id).jpg")
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        let icon = NSImage(named: NSImage.Name("EarthTemplate"))
            ?? NSImage(systemSymbolName: "globe", accessibilityDescription: "Desktop Earth View")
        icon?.size = NSSize(width: 18, height: 18)
        icon?.isTemplate = true
        bar.button?.image = icon
        bar.button?.toolTip = "Desktop Earth View"
        bar.menu = menu
        NotificationCenter.default.addObserver(self, selector: #selector(refreshLogin(_:)),
            name: NSMenu.didBeginTrackingNotification, object: menu)
        defaults.register(defaults: ["all": true, "minutes": 0])
        do {
            try files.createDirectory(at: folder, withIntermediateDirectories: true)
            guard let url = Bundle.main.url(forResource: "images", withExtension: "json") else {
                throw CocoaError(.fileNoSuchFile)
            }
            ids = try JSONDecoder().decode([String].self, from: Data(contentsOf: url))
            schedule()
        } catch { message = error.localizedDescription }
        rebuild()
    }

    @discardableResult
    func add(_ title: String, _ action: Selector? = nil) -> NSMenuItem {
        let item = menu.addItem(withTitle: title, action: action, keyEquivalent: "")
        item.target = self
        item.isEnabled = action != nil
        return item
    }

    func rebuild() {
        menu.removeAllItems()
        menu.autoenablesItems = false
        add(defaults.string(forKey: "location") ?? "Desktop Earth View")
        if !message.isEmpty { add(message) }
        add(busy ? "Loading…" : "Next Wallpaper", #selector(next)).isEnabled = !busy && !ids.isEmpty
        if let url = current, files.fileExists(atPath: url.path) {
            add("Save to Favourites", #selector(favourite))
            add("Save Original As…", #selector(save))
            add("View in Google Earth", #selector(view))
            if let credit = defaults.string(forKey: "credit") { add(credit) }
        }
        add("Open Favourites", #selector(openFavourites))
        menu.addItem(.separator())
        add("Apply to All Displays", #selector(displays)).state = defaults.bool(forKey: "all") ? .on : .off
        menu.addItem(.separator())
        for (minutes, title) in [(0,"Manual"),(15,"Every 15 Minutes"),(60,"Hourly"),(1440,"Every 24 Hours")] {
            let item = add(title, #selector(interval(_:)))
            item.tag = minutes
            item.state = defaults.integer(forKey: "minutes") == minutes ? .on : .off
        }
        menu.addItem(.separator())
        let startup = add("Launch at Login", #selector(toggleLogin))
        startup.state = SMAppService.mainApp.status == .enabled ? .on : .off
        add("Login Items Settings…", #selector(login))
        add("Quit Desktop Earth View", #selector(quit)).keyEquivalent = "q"
    }

    @objc func displays() {
        defaults.set(!defaults.bool(forKey: "all"), forKey: "all")
        rebuild()
    }

    @objc func interval(_ sender: NSMenuItem) {
        defaults.set(sender.tag, forKey: "minutes")
        schedule()
        rebuild()
    }

    func schedule() {
        timer?.invalidate()
        let minutes = defaults.integer(forKey: "minutes")
        guard minutes > 0 else { return }
        timer = Timer.scheduledTimer(timeInterval: Double(minutes * 60), target: self,
            selector: #selector(tick(_:)), userInfo: nil, repeats: true)
    }

    @objc func tick(_ timer: Timer) { next() }

    @objc func next() {
        guard !busy else { return }
        busy = true
        message = ""
        rebuild()
        Task { @MainActor in
            defer { busy = false; rebuild() }
            let previous = defaults.string(forKey: "photo") ?? ""
            for id in ids.shuffled().filter({ $0 != previous }).prefix(4) {
                guard let url = URL(string: "https://www.gstatic.com/prettyearth/assets/data/v3/\(id).json") else { continue }
                do {
                    let (data, response) = try await URLSession.shared.data(for: URLRequest(url: url, timeoutInterval: 12))
                    guard (response as? HTTPURLResponse)?.statusCode == 200 else { continue }
                    let photo = try JSONDecoder().decode(Photo.self, from: data)
                    guard let encoded = photo.dataUri.split(separator: ",", maxSplits: 1).last,
                          let jpeg = Data(base64Encoded: String(encoded)),
                          jpeg.starts(with: [0xff, 0xd8]), NSImage(data: jpeg) != nil else { continue }
                    do { try apply(photo, jpeg, id) }
                    catch { message = error.localizedDescription }
                    return
                } catch { continue }
            }
            message = "Couldn’t load a photo. Check your connection and retry."
        }
    }

    func apply(_ photo: Photo, _ jpeg: Data, _ id: String) throws {
        let url = folder.appendingPathComponent("Earth-\(id).jpg")
        try jpeg.write(to: url, options: .atomic)
        let screens = defaults.bool(forKey: "all") ? NSScreen.screens : Array(NSScreen.screens.prefix(1))
        for screen in screens {
            try NSWorkspace.shared.setDesktopImageURL(url, for: screen, options: [
                .imageScaling: NSNumber(value: NSImageScaling.scaleProportionallyUpOrDown.rawValue),
                .allowClipping: true
            ])
        }
        defaults.set(id, forKey: "photo")
        defaults.set(photo.geocode?.country ?? "Desktop Earth View #\(id)", forKey: "location")
        defaults.set(photo.attribution, forKey: "credit")
        defaults.set("https://earth.google.com/web/@\(photo.lat),\(photo.lng),0a,15000d,35y,0h,0t,0r", forKey: "link")
        // Retain recent wallpapers and any still in use on connected screens.
        var recent = defaults.stringArray(forKey: "recent") ?? []
        recent.removeAll { $0 == id }
        recent.append(id)
        let active = NSScreen.screens.compactMap { NSWorkspace.shared.desktopImageURL(for: $0)?.lastPathComponent }
        let keep = Set(recent.suffix(12))
        recent.removeAll { old in
            let name = "Earth-\(old).jpg"
            guard !keep.contains(old), !active.contains(name) else { return false }
            try? files.removeItem(at: folder.appendingPathComponent(name))
            return true
        }
        defaults.set(recent, forKey: "recent")
    }

    var favourites: URL { folder.appendingPathComponent("Favourites", isDirectory: true) }
    @objc func favourite() {
        guard let url = current else { return }
        do {
            try files.createDirectory(at: favourites, withIntermediateDirectories: true)
            let dest = favourites.appendingPathComponent(url.lastPathComponent)
            if !files.fileExists(atPath: dest.path) { try files.copyItem(at: url, to: dest) }
            message = "Saved to Favourites"
        } catch { message = error.localizedDescription }
        rebuild()
    }
    @objc func openFavourites() {
        do {
            try files.createDirectory(at: favourites, withIntermediateDirectories: true)
            NSWorkspace.shared.open(favourites)
        } catch { NSApp.presentError(error) }
    }
    @objc func save() {
        guard let url = current else { return }
        NSApp.activate(ignoringOtherApps: true)
        let panel = NSSavePanel()
        panel.nameFieldStringValue = url.lastPathComponent
        if panel.runModal() == .OK, let dest = panel.url {
            do { try Data(contentsOf: url).write(to: dest, options: .atomic) }
            catch { NSApp.presentError(error) }
        }
    }
    @objc func view() {
        if let link = defaults.string(forKey: "link"), let url = URL(string: link) {
            NSWorkspace.shared.open(url)
        }
    }
    @objc func refreshLogin(_ notification: Notification) {
        menu.items.first { $0.action == #selector(toggleLogin) }?.state =
            SMAppService.mainApp.status == .enabled ? .on : .off
    }

    @objc func toggleLogin() {
        let service = SMAppService.mainApp
        do {
            switch service.status {
            case .enabled:
                try service.unregister()
            case .requiresApproval:
                login()
            default:
                try service.register()
                if service.status == .requiresApproval { login() }
            }
            message = service.status == .requiresApproval ? "Approve Desktop Earth View in Login Items" : ""
        } catch {
            message = "Check Login Items Settings"
            NSApp.presentError(error)
        }
        rebuild()
    }

    @objc func login() {
        NSWorkspace.shared.open(URL(string: "x-apple.systempreferences:com.apple.LoginItems-Settings.extension")!)
    }
    @objc func quit() { NSApp.terminate(nil) }
}

MainActor.assumeIsolated {
    let app = NSApplication.shared
    let delegate = EarthView()
    app.delegate = delegate
    app.setActivationPolicy(.accessory)
    withExtendedLifetime(delegate) {
        app.run()
    }
}
