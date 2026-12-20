import Foundation

// Regras puras: nada aqui lê o sistema, para poder ser testado.

struct BatteryReading {
    var date: Date
    var percent: Int
    var onBattery: Bool
    var charging: Bool
    var milliamps: Double   // corrente de descarga, sempre positiva
    var remainingMah: Double
    var fullMah: Double
    var chargeMilliamps: Double = 0       // corrente de carga, quando está na tomada
    var systemMinutesToFull: Double? = nil // estimativa do macOS até 100%
    var systemMinutesToEmpty: Double? = nil // estimativa do macOS até acabar
}

struct ProcessSample {
    var pid: Int32
    var parent: Int32
    var cpuSeconds: Double
    var path: String
}

struct ProgramUsage: Equatable {
    var name: String
    var cores: Double
    var minutes: Int
}

struct StuckProcess: Equatable {
    var pid: Int32
    var path: String
    var app: String
    var cores: Double
    var minutes: Int
}

struct Alert: Equatable {
    var key: String
    var title: String
    var body: String
}

enum Limits {
    static let window: TimeInterval = 10 * 60      // média do gasto e tempo mínimo antes de avisar
    static let minimumWatch: TimeInterval = 5 * 60 // antes disso, a queda da carga ainda diz pouco
    static let gap: TimeInterval = 180             // intervalo maior que isso: o Mac dormiu
    static let fastPercentPerHour = 18.0
    static let busyCores = 0.5
    static let lowMinutes = 30.0
    static let lowPercent = 10
    static let criticalPercent = 5
    static let repeatAfter: TimeInterval = 60 * 60
    // Trabalham em segundo plano de propósito, mesmo com a janela fechada.
    static let backgroundApps: Set<String> = ["OrbStack", "Docker", "Google Drive", "Dropbox"]
}

// MARK: - Textos

func durationText(minutes: Double) -> String {
    let total = max(0, Int(minutes.rounded()))
    return total < 60 ? "\(total) min" : String(format: "%dh%02d", total / 60, total % 60)
}

func coresText(_ cores: Double) -> String {
    if cores < 0.95 { return "\(Int((cores * 100).rounded()))% de um núcleo" }
    let rounded = Int(cores.rounded())
    return rounded == 1 ? "1 núcleo" : "\(rounded) núcleos"
}

func barTitle(_ now: BatteryReading, minutesLeft: Double?, minutesToFull: Double? = nil) -> String {
    if now.charging {
        guard let minutesToFull else { return "🔌 \(now.percent)% · carregando" }
        return "🔌 \(now.percent)% · cheio em \(durationText(minutes: minutesToFull))"
    }
    if !now.onBattery { return "🔌 \(now.percent)% · na tomada" }
    guard let minutesLeft else { return "🔋 \(now.percent)% · calculando" }
    return "🔋 \(now.percent)% · acaba em \(durationText(minutes: minutesLeft))"
}

// MARK: - Programas

func parseCpuTime(_ text: String) -> Double? {
    var seconds = 0.0
    for part in text.split(separator: ":") {
        guard let value = Double(part) else { return nil }
        seconds = seconds * 60 + value
    }
    return seconds
}

func parseProcesses(_ output: String) -> [ProcessSample] {
    output.split(separator: "\n").compactMap { line in
        let parts = line.split(separator: " ", maxSplits: 3, omittingEmptySubsequences: true)
        guard parts.count == 4, let pid = Int32(parts[0]), let parent = Int32(parts[1]),
              let cpu = parseCpuTime(String(parts[2])) else { return nil }
        return ProcessSample(pid: pid, parent: parent, cpuSeconds: cpu,
                             path: parts[3].trimmingCharacters(in: .whitespaces))
    }
}

/// Nome do app de fora: um processo auxiliar do Chrome conta como Google Chrome.
func programName(_ path: String) -> String {
    if path.contains("/claude/versions/") || path.hasSuffix("/claude") || path == "claude" { return "Claude Code" }
    if let app = path.split(separator: "/").first(where: { $0.hasSuffix(".app") }) { return String(app.dropLast(4)) }
    return path.split(separator: "/").last.map(String.init) ?? path
}

/// Auxiliar cujo app principal já fechou: o que aconteceu com o Notion.
func isOrphanHelper(_ process: ProcessSample, among all: [ProcessSample]) -> Bool {
    let path = process.path
    guard process.parent == 1, !path.hasPrefix("/System/"), path.contains(".app/Contents/Frameworks/"),
          !path.contains("/XPCServices/"), let end = path.range(of: ".app/") else { return false }
    if Limits.backgroundApps.contains(programName(path)) { return false }
    let main = path[..<end.upperBound] + "Contents/MacOS/"
    return !all.contains { $0.path.hasPrefix(main) }
}

// MARK: - Histórico

struct Monitor {
    private(set) var readings: [BatteryReading] = []
    private(set) var programs: [ProgramUsage] = []
    private(set) var stuck: [StuckProcess] = []
    private var lastProcesses: [Int32: ProcessSample] = [:]
    private var lastProcessDate: Date?
    private var busySince: [String: Date] = [:]
    private var stuckSince: [Int32: Date] = [:]
    private var sentAt: [String: Date] = [:]

    mutating func add(_ reading: BatteryReading, processes: [ProcessSample]) {
        if let last = readings.last,
           reading.date.timeIntervalSince(last.date) > Limits.gap || last.onBattery != reading.onBattery {
            readings = []
        }
        readings.append(reading)
        readings.removeAll { reading.date.timeIntervalSince($0.date) > Limits.window }
        if !reading.onBattery { sentAt = sentAt.filter { !$0.key.hasPrefix("low") } }
        measure(processes, at: reading.date)
    }

    private mutating func measure(_ processes: [ProcessSample], at date: Date) {
        defer {
            lastProcesses = Dictionary(processes.map { ($0.pid, $0) }, uniquingKeysWith: { $1 })
            lastProcessDate = date
        }
        guard let previous = lastProcessDate else { return }
        let elapsed = date.timeIntervalSince(previous)
        guard elapsed > 0, elapsed <= Limits.gap else {
            busySince = [:]; stuckSince = [:]; programs = []; stuck = []
            return
        }
        var cores: [String: Double] = [:]
        var orphans: [(ProcessSample, Double)] = []
        for process in processes {
            guard let before = lastProcesses[process.pid], before.path == process.path else { continue }
            let used = max(0, process.cpuSeconds - before.cpuSeconds) / elapsed
            cores[programName(process.path), default: 0] += used
            if used >= Limits.busyCores, isOrphanHelper(process, among: processes) { orphans.append((process, used)) }
        }
        let busy = cores.filter { $0.value >= Limits.busyCores }
        busySince = busySince.filter { busy[$0.key] != nil }
        for name in busy.keys where busySince[name] == nil { busySince[name] = previous }
        programs = cores.filter { $0.value >= 0.02 }.sorted { $0.value > $1.value }.prefix(5).map { name, used in
            ProgramUsage(name: name, cores: used, minutes: busySince[name].map { Int(date.timeIntervalSince($0) / 60) } ?? 0)
        }
        let orphanIds = Set(orphans.map { $0.0.pid })
        stuckSince = stuckSince.filter { orphanIds.contains($0.key) }
        stuck = orphans.map { process, used in
            let since = stuckSince[process.pid] ?? previous
            stuckSince[process.pid] = since
            return StuckProcess(pid: process.pid, path: process.path, app: programName(process.path),
                                cores: used, minutes: Int(date.timeIntervalSince(since) / 60))
        }
    }

    /// Consumo médio de verdade: quanto a carga caiu desde a leitura mais antiga da janela.
    /// A corrente que a bateria informa é uma foto de um instante por minuto e varia até 7 vezes de um
    /// minuto para o outro (medido em 20/12/2026); a queda da carga, com precisão de 1 mAh, inclui os picos e as pausas.
    private var averageMilliamps: Double? {
        guard let first = readings.first, let last = readings.last, last.onBattery else { return nil }
        let hours = last.date.timeIntervalSince(first.date) / 3600
        guard hours * 3600 >= Limits.minimumWatch else { return nil }
        let used = first.remainingMah - last.remainingMah
        return used > 0 ? used / hours : nil
    }

    /// Pela queda real da carga; nos primeiros minutos, a estimativa do próprio macOS.
    var minutesLeft: Double? {
        guard let last = readings.last, last.onBattery else { return nil }
        if let average = averageMilliamps { return last.remainingMah / average * 60 }
        return last.systemMinutesToEmpty
    }

    private var averageChargeMilliamps: Double? {
        guard let last = readings.last, last.charging, readings.count >= 2 else { return nil }
        let average = readings.map(\.chargeMilliamps).reduce(0, +) / Double(readings.count)
        return average > 1 ? average : nil
    }

    /// Até 100%: vale a do macOS, que já conta a carga mais lenta no fim.
    var minutesToFull: Double? {
        guard let last = readings.last, last.charging, let minutes = last.systemMinutesToFull, minutes > 0 else { return nil }
        return minutes
    }

    /// Até 80%, a parte rápida da carga, pelo ritmo real dos últimos minutos.
    var minutesTo80: Double? {
        guard let average = averageChargeMilliamps, let last = readings.last, last.percent < 80 else { return nil }
        return max(0, 0.8 * last.fullMah - last.remainingMah) / average * 60
    }

    /// Quanto meia hora a mais na tomada acrescenta, sem passar de 100%.
    var halfHourGain: Int? {
        guard let average = averageChargeMilliamps, let last = readings.last, last.fullMah > 0 else { return nil }
        return min(100 - last.percent, Int((average * 0.5 / last.fullMah * 100).rounded()))
    }

    var percentPerHour: Double? {
        guard let average = averageMilliamps, let last = readings.last, last.fullMah > 0 else { return nil }
        return average / last.fullMah * 100
    }

    private var watchedLongEnough: Bool {
        guard let first = readings.first, let last = readings.last else { return false }
        return last.date.timeIntervalSince(first.date) >= Limits.window - 90
    }

    /// Avisos que valem agora. O mesmo assunto só volta depois de uma hora.
    mutating func dueAlerts() -> [Alert] {
        guard let now = readings.last else { return [] }
        let candidates = [lowBattery(now)] + stuck.map(stuckAlert) + [fastDrain()]
        return candidates.compactMap { $0 }.filter { alert in
            if let sent = sentAt[alert.key], now.date.timeIntervalSince(sent) < Limits.repeatAfter { return false }
            sentAt[alert.key] = now.date
            return true
        }
    }

    private func lowBattery(_ now: BatteryReading) -> Alert? {
        guard now.onBattery, let minutes = minutesLeft else { return nil }
        guard minutes <= Limits.lowMinutes || now.percent <= Limits.lowPercent else { return nil }
        let key = now.percent <= Limits.criticalPercent ? "low-critical" : "low"
        return Alert(key: key, title: "🔋 Bateria acabando: \(now.percent)%",
                     body: "Restam uns \(durationText(minutes: minutes)). Ligue na tomada.")
    }

    private func stuckAlert(_ item: StuckProcess) -> Alert? {
        guard item.minutes >= 9 else { return nil }
        return Alert(key: "stuck-\(item.pid)", title: "⚠️ \(item.app) parece travado",
                     body: "O \(item.app) está fechado, mas um processo dele usa \(coresText(item.cores)) há \(durationText(minutes: Double(item.minutes))). Clique na 🔋 para encerrar.")
    }

    private func fastDrain() -> Alert? {
        guard let rate = percentPerHour, rate >= Limits.fastPercentPerHour, watchedLongEnough else { return nil }
        if stuck.contains(where: { $0.minutes >= 9 }) { return nil }  // o aviso de travado já explica
        let title = "🔋 Bateria caindo \(Int(rate.rounded()))% por hora"
        guard let top = programs.first, top.cores >= Limits.busyCores else {
            return Alert(key: "fast", title: title,
                         body: "Nenhum programa se destaca. Baixe o brilho da tela e feche o que não estiver usando.")
        }
        return Alert(key: "fast", title: title,
                     body: "\(top.name) está usando \(coresText(top.cores)) há \(durationText(minutes: Double(top.minutes))). \(suggestion(for: top.name))")
    }
}

// MARK: - Status

enum Status: String {
    case normal = "🟢 Tudo normal"
    case fast = "🟡 Gastando rápido demais"
    case stuck = "🟠 Programa travado"
    case low = "🔴 Bateria acabando"

    var dot: String { String(rawValue.prefix(1)) }
}

extension Monitor {
    var status: Status {
        guard let now = readings.last else { return .normal }
        if now.onBattery, now.percent <= Limits.lowPercent || (minutesLeft ?? .infinity) <= Limits.lowMinutes { return .low }
        if stuck.contains(where: { $0.minutes >= 3 }) { return .stuck }
        if let rate = percentPerHour, rate >= Limits.fastPercentPerHour { return .fast }
        return .normal
    }

    var title: String {
        guard let now = readings.last else { return "🔋 …" }
        return "\(barTitle(now, minutesLeft: minutesLeft, minutesToFull: minutesToFull)) \(status.dot)"
    }
}

func suggestion(for program: String) -> String {
    switch program {
    case "OrbStack", "Docker": return "É o Docker: feche se não estiver programando."
    case "Google Chrome", "Safari", "Firefox": return "Feche abas com vídeo ou páginas pesadas."
    case "Claude Code", "node", "Python", "python3", "Maestri": return "Se for teste ou agente trabalhando, é normal: ligue na tomada."
    case "mds", "mds_stores", "mdworker_shared", "kernel_task", "backupd", "photoanalysisd", "WindowServer":
        return "É do próprio Mac e costuma parar sozinho. Se durar horas, reinicie."
    default: return "Se não estiver usando, feche."
    }
}
