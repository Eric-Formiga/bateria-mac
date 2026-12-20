import AppKit
import UserNotifications

/// Barra do menu, avisos e o botão Encerrar. As regras ficam em Logic.swift.
final class App: NSObject, NSApplicationDelegate, NSMenuDelegate, UNUserNotificationCenterDelegate {
    private let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
    private let menu = NSMenu()
    private var monitor = Monitor()
    private var timer: Timer?

    func applicationDidFinishLaunching(_ notification: Notification) {
        item.button?.title = "🔋 …"
        menu.delegate = self
        item.menu = menu
        let center = UNUserNotificationCenter.current()
        center.delegate = self
        center.requestAuthorization(options: [.alert, .sound]) { _, _ in }
        refresh()
        // A segunda leitura vem logo, para a barra não ficar em "calculando"; depois, uma por minuto.
        DispatchQueue.main.asyncAfter(deadline: .now() + 15) { self.refresh() }
        timer = Timer.scheduledTimer(withTimeInterval: 60, repeats: true) { _ in self.refresh() }
        timer?.tolerance = 10
        NSWorkspace.shared.notificationCenter.addObserver(forName: NSWorkspace.didWakeNotification, object: nil, queue: .main) { _ in
            self.refresh()
        }
    }

    private func refresh() {
        guard let battery = readBattery() else { item.button?.title = "🔋 sem leitura"; return }
        monitor.add(battery, processes: readProcesses())
        item.button?.title = monitor.title
        monitor.dueAlerts().forEach(send)
    }

    // MARK: Menu

    func menuNeedsUpdate(_ menu: NSMenu) {
        menu.removeAllItems()
        addText(monitor.status.rawValue)
        if let charging = chargingText() { addText(charging) }
        if let gain = monitor.halfHourGain, gain > 0 { addText("Meia hora na tomada: +\(gain)%") }
        if let rate = monitor.percentPerHour, let minutes = monitor.minutesLeft {
            addText("Gastando \(Int(rate.rounded()))% por hora · acaba em \(durationText(minutes: minutes))")
        }
        menu.addItem(.separator())
        addText("O que mais usa o processador")
        if monitor.programs.isEmpty { addText("   medindo…") }
        for program in monitor.programs {
            let time = program.minutes > 0 ? " · há \(durationText(minutes: Double(program.minutes)))" : ""
            addText("   \(program.name): \(coresText(program.cores))\(time)")
        }
        if !monitor.stuck.isEmpty { menu.addItem(.separator()) }
        for stuck in monitor.stuck {
            let entry = NSMenuItem(title: "Encerrar o processo travado do \(stuck.app)…", action: #selector(endStuck), keyEquivalent: "")
            entry.target = self
            entry.representedObject = stuck
            menu.addItem(entry)
        }
        menu.addItem(.separator())
        let test = NSMenuItem(title: "Testar um aviso", action: #selector(testAlert), keyEquivalent: "")
        test.target = self
        menu.addItem(test)
        menu.addItem(NSMenuItem(title: "Sair", action: #selector(NSApplication.terminate), keyEquivalent: "q"))
    }

    private func chargingText() -> String? {
        let parts = [monitor.minutesTo80.map { "80% em \(durationText(minutes: $0))" },
                     monitor.minutesToFull.map { "cheio em \(durationText(minutes: $0))" }].compactMap { $0 }
        return parts.isEmpty ? nil : "Carregando: " + parts.joined(separator: " · ")
    }

    private func addText(_ text: String) {
        let entry = NSMenuItem(title: text, action: nil, keyEquivalent: "")
        entry.isEnabled = false
        entry.attributedTitle = NSAttributedString(string: text, attributes: [.foregroundColor: NSColor.labelColor, .font: NSFont.menuFont(ofSize: 0)])
        menu.addItem(entry)
    }

    // MARK: Encerrar, sempre com confirmação

    @objc private func endStuck(_ sender: NSMenuItem) {
        guard let stuck = sender.representedObject as? StuckProcess else { return }
        guard confirm("Encerrar o processo do \(stuck.app)?",
                      "O \(stuck.app) parece fechado, mas este processo usa \(coresText(stuck.cores)). Se o app estiver aberto, salve o que estiver fazendo antes."),
              isRunning(stuck) else { return }
        kill(stuck.pid, SIGTERM)
        DispatchQueue.main.asyncAfter(deadline: .now() + 4) {
            if isRunning(stuck), self.confirm("O processo não respondeu. Forçar?", "Ele será encerrado na hora."), isRunning(stuck) {
                kill(stuck.pid, SIGKILL)
            }
            self.refresh()
        }
    }

    private func confirm(_ title: String, _ text: String) -> Bool {
        NSApp.activate(ignoringOtherApps: true)
        let alert = NSAlert()
        alert.messageText = title
        alert.informativeText = text
        alert.addButton(withTitle: "Cancelar")
        alert.addButton(withTitle: "Encerrar")
        return alert.runModal() == .alertSecondButtonReturn
    }

    // MARK: Avisos

    @objc private func testAlert() {
        send(Alert(key: "test", title: "🔋 Os avisos estão funcionando", body: "É assim que o Bateria avisa quando algo gasta demais."))
    }

    private func send(_ alert: Alert) {
        let content = UNMutableNotificationContent()
        content.title = alert.title
        content.body = alert.body
        content.sound = .default
        UNUserNotificationCenter.current().add(UNNotificationRequest(identifier: alert.key, content: content, trigger: nil))
    }

    func userNotificationCenter(_ center: UNUserNotificationCenter, willPresent notification: UNNotification,
                                withCompletionHandler done: @escaping (UNNotificationPresentationOptions) -> Void) {
        done([.banner, .list, .sound])
    }
}

/// `Bateria --ver`: mostra no terminal o que iria para a barra, sem abrir o app.
func printOnce() {
    var monitor = Monitor()
    for round in 0..<2 {
        if round > 0 { Thread.sleep(forTimeInterval: 8) }
        if let battery = readBattery() { monitor.add(battery, processes: readProcesses()) }
    }
    print(monitor.title, "|", monitor.status.rawValue, "|", monitor.percentPerHour.map { "\(Int($0.rounded()))%/h" } ?? "-")
    if let to80 = monitor.minutesTo80 { print("  80% em \(durationText(minutes: to80))") }
    if let gain = monitor.halfHourGain { print("  meia hora na tomada: +\(gain)%") }
    monitor.programs.forEach { print("  \($0.name): \(coresText($0.cores))") }
}

if CommandLine.arguments.contains("--ver") {
    printOnce()
} else {
    let app = NSApplication.shared
    let delegate = App()
    app.delegate = delegate
    app.setActivationPolicy(.accessory)
    app.run()
}
