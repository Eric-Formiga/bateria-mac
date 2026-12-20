import Foundation
import IOKit
import IOKit.ps

// Leitura do Mac: bateria e processos.

func readBattery() -> BatteryReading? {
    guard let blob = IOPSCopyPowerSourcesInfo()?.takeRetainedValue(),
          let list = IOPSCopyPowerSourcesList(blob)?.takeRetainedValue() as? [CFTypeRef],
          let source = list.first,
          let info = IOPSGetPowerSourceDescription(blob, source)?.takeUnretainedValue() as? [String: Any],
          let percent = info[kIOPSCurrentCapacityKey] as? Int else { return nil }
    let service = IOServiceGetMatchingService(kIOMainPortDefault, IOServiceMatching("AppleSmartBattery"))
    guard service != 0 else { return nil }
    defer { IOObjectRelease(service) }
    func number(_ key: String) -> Double? {
        let value = IORegistryEntryCreateCFProperty(service, key as CFString, kCFAllocatorDefault, 0)?.takeRetainedValue()
        return (value as? NSNumber).map { Double($0.int64Value) }
    }
    guard let remaining = number("AppleRawCurrentCapacity"), let full = number("AppleRawMaxCapacity"),
          let amperage = number("Amperage") else { return nil }
    return BatteryReading(date: Date(), percent: percent,
                          onBattery: info[kIOPSPowerSourceStateKey] as? String == kIOPSBatteryPowerValue,
                          charging: info[kIOPSIsChargingKey] as? Bool ?? false,
                          milliamps: max(0, -amperage), remainingMah: remaining, fullMah: full,
                          chargeMilliamps: max(0, amperage),
                          systemMinutesToFull: minutesToFull(info, battery: number),
                          systemMinutesToEmpty: (info[kIOPSTimeToEmptyKey] as? Int).flatMap { $0 > 0 ? Double($0) : nil })
}

func readProcesses() -> [ProcessSample] {
    let ps = Process(), pipe = Pipe()
    ps.executableURL = URL(fileURLWithPath: "/bin/ps")
    ps.arguments = ["-axo", "pid=,ppid=,time=,comm="]
    ps.environment = ["LC_ALL": "C"]
    ps.standardOutput = pipe
    guard (try? ps.run()) != nil else { return [] }
    let data = pipe.fileHandleForReading.readDataToEndOfFile()
    ps.waitUntilExit()
    return parseProcesses(String(decoding: data, as: UTF8.self))
}

func isRunning(_ item: StuckProcess) -> Bool {
    readProcesses().contains { $0.pid == item.pid && $0.path == item.path }
}

/// Estimativa do macOS até 100%. A lista de fontes de energia às vezes diz "sem estimativa" enquanto
/// a própria bateria ainda informa a média dela; 65535 quer dizer "não sei".
private func minutesToFull(_ info: [String: Any], battery: (String) -> Double?) -> Double? {
    if let minutes = info[kIOPSTimeToFullChargeKey] as? Int, minutes > 0 { return Double(minutes) }
    guard let average = battery("AvgTimeToFull"), average > 0, average < 65535 else { return nil }
    return average
}
