import Foundation

var failures = 0
func check(_ name: String, _ ok: Bool) { print(ok ? "ok   \(name)" : "FAIL \(name)"); if !ok { failures += 1 } }

let start = Date(timeIntervalSince1970: 1_800_000_000)
let notion = "/private/var/T/AppTranslocation/X/d/Notion.app/Contents/Frameworks/Notion Helper.app/Contents/MacOS/Notion Helper"
let notionMain = "/private/var/T/AppTranslocation/X/d/Notion.app/Contents/MacOS/Notion"

/// A carga cai de verdade conforme o consumo, como na bateria real.
func battery(_ minute: Double, percent: Int = 64, mA: Double = 450, onBattery: Bool = true, charging: Bool = false,
             system: Double? = nil) -> BatteryReading {
    BatteryReading(date: start.addingTimeInterval(minute * 60), percent: percent, onBattery: onBattery, charging: charging,
                   milliamps: mA, remainingMah: 4600 * Double(percent) / 100 - (onBattery ? mA * minute / 60 : 0),
                   fullMah: 4600, systemMinutesToEmpty: system)
}
/// Roda minuto a minuto com um processo usando `cores` núcleos e devolve tudo que foi avisado.
func simulate(minutes: Int, mA: Double, percent: Int = 64, onBattery: Bool = true, path: String, parent: Int32 = 1,
              cores: Double, extra: [ProcessSample] = []) -> (Monitor, [Alert]) {
    var monitor = Monitor(); var alerts: [Alert] = []
    for m in 0...minutes {
        let p = ProcessSample(pid: 50, parent: parent, cpuSeconds: Double(m) * 60 * cores, path: path)
        monitor.add(battery(Double(m), percent: percent, mA: mA, onBattery: onBattery), processes: [p] + extra)
        alerts += monitor.dueAlerts()
    }
    return (monitor, alerts)
}

check("texto da barra", barTitle(battery(0), minutesLeft: 190) == "🔋 64% · acaba em 3h10")
check("texto carregando", barTitle(battery(0, onBattery: false, charging: true), minutesLeft: nil) == "🔌 64% · carregando")
check("texto cheio na tomada", barTitle(battery(0, onBattery: false), minutesLeft: nil) == "🔌 64% · na tomada")
check("minutos", durationText(minutes: 25) == "25 min" && durationText(minutes: 59.6) == "1h00" && durationText(minutes: 125) == "2h05")
check("tempo do ps", parseCpuTime("4438:14.42") == 266294.42 && parseCpuTime("1:02:03") == 3723)
let parsed = parseProcesses("  50     1 4438:14.42 \(notion)\n lixo\n")
check("lê linha do ps com espaço no caminho", parsed.count == 1 && parsed[0].path == notion && parsed[0].pid == 50)
check("agrupa auxiliares", programName("/Applications/Google Chrome.app/Contents/Frameworks/X.framework/Helpers/Google Chrome Helper.app/Contents/MacOS/H") == "Google Chrome")
check("nome do Claude", programName("/Users/x/.local/share/claude/versions/2.1.353") == "Claude Code")

let (calm, none) = simulate(minutes: 30, mA: 450, path: "/usr/bin/x", cores: 0.1)
check("uso normal não avisa", none.isEmpty)
check("estimativa pela queda real da carga", abs((calm.minutesLeft ?? 0) - 2719.0 / 450 * 60) < 1)

// O caso de 20/12: a corrente informada pula entre picos e pausas a cada minuto; vale a queda da carga.
var spiky = Monitor(); var mah = 3516.0
for m in 0...10 {
    let mA = m % 2 == 0 ? 2219.0 : 295.0
    spiky.add(BatteryReading(date: start.addingTimeInterval(Double(m) * 60), percent: 76, onBattery: true, charging: false,
                             milliamps: mA, remainingMah: mah, fullMah: 4600), processes: [])
    mah -= 700.0 / 60  // consumo real: 700 mA
}
check("picos de corrente não enganam a estimativa", abs((spiky.percentPerHour ?? 0) - 700.0 / 4600 * 100) < 0.5)
var fresh = Monitor()
fresh.add(battery(0, mA: 2219, system: 349), processes: []); fresh.add(battery(1, mA: 2219, system: 349), processes: [])
check("recém-aberto: usa a estimativa do macOS e não acende o amarelo", fresh.minutesLeft == 349 && fresh.status == .normal)
check("recém-aberto sem estimativa do macOS: calculando", Monitor().minutesLeft == nil)

let (_, stuck) = simulate(minutes: 30, mA: 1058, path: notion, cores: 5)
check("travado avisa uma vez, sem aviso duplo", stuck.count == 1 && stuck[0].title.contains("Notion parece travado"))
check("travado diz o motivo", stuck.first?.body.contains("5 núcleos") == true && stuck.first?.body.contains("fechado") == true)
let (_, stuckAC) = simulate(minutes: 12, mA: 0, onBattery: false, path: notion, cores: 5)
check("travado avisa também na tomada", stuckAC.count == 1)
let main = ProcessSample(pid: 9, parent: 1, cpuSeconds: 1, path: notionMain)
let (_, open) = simulate(minutes: 12, mA: 450, path: notion, cores: 5, extra: [main])
check("app aberto não é travado", open.isEmpty)
let orb = "/Applications/OrbStack.app/Contents/Frameworks/OrbStack Helper.app/Contents/MacOS/OrbStack Helper"
let (_, docker) = simulate(minutes: 12, mA: 1058, path: orb, cores: 3)
check("Docker nunca é tratado como travado", docker.count == 1 && docker[0].key == "fast" && docker[0].body.contains("Docker"))

let (_, fast) = simulate(minutes: 12, mA: 1058, path: "/Applications/Jogo.app/Contents/MacOS/Jogo", cores: 4)
check("gasto rápido: ritmo, programa e sugestão", fast.count == 1 && fast[0].title.contains("23% por hora") && fast[0].body.contains("Jogo está usando 4 núcleos") && fast[0].body.contains("feche"))
let (_, early) = simulate(minutes: 5, mA: 1058, path: "/Applications/Jogo.app/Contents/MacOS/Jogo", cores: 4)
check("pico curto não avisa", early.isEmpty)
let (_, twoHours) = simulate(minutes: 125, mA: 1058, path: "/Applications/Jogo.app/Contents/MacOS/Jogo", cores: 4)
check("repete só depois de uma hora", twoHours.count == 2)

let (_, low) = simulate(minutes: 6, mA: 450, percent: 8, path: "/usr/bin/x", cores: 0.1)
check("bateria baixa", low.count == 1 && low[0].body.contains("Ligue na tomada"))
let (_, lowAC) = simulate(minutes: 3, mA: 0, percent: 8, onBattery: false, path: "/usr/bin/x", cores: 0.1)
check("na tomada não avisa bateria baixa", lowAC.isEmpty)

var slept = Monitor()
slept.add(battery(0, mA: 1058), processes: []); slept.add(battery(1, mA: 1058), processes: []); slept.add(battery(60, mA: 300), processes: [])
check("depois de dormir, recomeça a conta", slept.minutesLeft == nil)

check("status normal na barra", calm.status == .normal && calm.title == "🔋 64% · acaba em 6h03 🟢")
check("status gastando rápido", simulate(minutes: 6, mA: 1058, path: "/usr/bin/x", cores: 1).0.status == .fast)
check("status travado", simulate(minutes: 5, mA: 450, path: notion, cores: 5).0.status == .stuck)
check("status acabando", simulate(minutes: 6, mA: 450, percent: 8, path: "/usr/bin/x", cores: 0.1).0.status == .low)
check("na tomada com pouca carga fica normal", simulate(minutes: 2, mA: 0, percent: 8, onBattery: false, path: "/usr/bin/x", cores: 0.1).0.status == .normal)

func charging(_ minute: Double, percent: Int, mA: Double, systemFull: Double?) -> BatteryReading {
    BatteryReading(date: start.addingTimeInterval(minute * 60), percent: percent, onBattery: false, charging: true,
                   milliamps: 0, remainingMah: 4573 * Double(percent) / 100, fullMah: 4573, chargeMilliamps: mA,
                   systemMinutesToFull: systemFull)
}
var plugged = Monitor()
plugged.add(charging(0, percent: 42, mA: 2426, systemFull: 135), processes: [])
check("recarga: barra calcula antes da 2ª leitura", plugged.title == "🔌 42% · cheio em 2h15 🟢")
plugged.add(charging(1, percent: 42, mA: 2426, systemFull: 135), processes: [])
check("recarga: 80% pelo ritmo real", abs((plugged.minutesTo80 ?? 0) - 43) < 1)
check("recarga: meia hora rende", plugged.halfHourGain == 27)
var almost = Monitor()
almost.add(charging(0, percent: 90, mA: 900, systemFull: 40), processes: []); almost.add(charging(1, percent: 90, mA: 900, systemFull: 40), processes: [])
check("recarga: acima de 80% só mostra o cheio", almost.minutesTo80 == nil && almost.halfHourGain == 10)
var unknown = Monitor()
unknown.add(charging(0, percent: 42, mA: 2426, systemFull: nil), processes: [])
check("recarga sem estimativa do Mac", unknown.title == "🔌 42% · carregando 🟢")

print(failures == 0 ? "TODOS PASSARAM" : "\(failures) FALHARAM"); exit(failures == 0 ? 0 : 1)
