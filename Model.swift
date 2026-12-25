import SwiftUI
import ServiceManagement

func sizeText(_ bytes: Int64) -> String {
    let units = ["B","KB","MB","GB","TB"]
    var amount = Double(bytes), index = 0
    while amount >= 1000 && index < 4 { amount /= 1000; index += 1 }
    if bytes == 0 { return "0 MB" }
    return String(format:index == 0 || amount >= 100 ? "%.0f %@" : "%.1f %@",amount,units[index])
}
func running(_ source:Source) -> Bool {
    guard let id = source.bundle else { return false }
    return !NSRunningApplication.runningApplications(withBundleIdentifier:id).isEmpty
}
func activeSources() -> Set<Source> { Set(Source.allCases.filter(running)) }

func xcodeInUse() -> Bool {
    if !NSRunningApplication.runningApplications(withBundleIdentifier:"com.apple.dt.Xcode").isEmpty { return true }
    let process = Process(), pipe = Pipe()
    process.executableURL = URL(fileURLWithPath:"/bin/ps")
    process.arguments = ["-ax","-o","ucomm="]
    process.standardOutput = pipe
    do { try process.run() } catch { return true }
    let data = pipe.fileHandleForReading.readDataToEndOfFile()
    process.waitUntilExit()
    let tools:Set<String> = ["xcodebuild","Xcode","swiftc","swift-frontend","XCBBuildService","clang","clang++","devicectl"]
    return process.terminationStatus != 0 || !tools.isDisjoint(with:String(decoding:data,as:UTF8.self).components(separatedBy:.whitespacesAndNewlines))
}
enum Page: Equatable { case home, settings, confirm, schedule, details(Source), inspect(ReviewItem) }

@MainActor final class Model: ObservableObject {
    private let defaults = UserDefaults.standard
    @Published var page = Page.home
    @Published var report = Report()
    @Published var deep = false
    @Published var reviews: [ReviewItem] = []
    @Published var reviewStatus = ""
    var reviewTotal:Int64 { reviews.reduce(0) { $0 + $1.bytes } }
    @Published var busy = false
    @Published var cleaning = false
    @Published var visible = false
    @Published var stamp: Date?
    @Published var free = "—"
    @Published var enabled: Set<Source> = []
    @Published var period = 7
    @Published var auto = false
    @Published var lights = true
    @Published var next: Date?
    @Published var feedback = ""
    @Published var summary = ""
    @Published var login = false
    @Published var loginHint = ""
    @Published var recovery: URL?
    var selected: [Batch] { report.chosen(enabled) }
    var total: Int64 { selected.reduce(0) { $0 + $1.bytes } }
    var status: String {
        if cleaning { return "正在移入废纸篓…" }
        if busy { return "正在检查缓存…" }
        if let stamp { return stamp.formatted(.dateTime.hour().minute()) + " 已扫描" }
        return "准备扫描"
    }
    init() {
        let initial: [Source] = defaults.bool(forKey:"auto") ? [.chrome,.pip,.brew] : Source.allCases
        defaults.register(defaults:["period":7,"lights":true,"sources":initial.map(\.rawValue)])
        enabled = Set((defaults.stringArray(forKey:"sources") ?? []).compactMap(Source.init(rawValue:)))
        period = defaults.integer(forKey:"period")
        if ![7,14,30].contains(period) { period = 7 }
        lights = defaults.bool(forKey:"lights")
        if defaults.bool(forKey:"auto") { defaults.set(enabled.map(\.rawValue),forKey:"sources") }
        auto = defaults.bool(forKey:"auto")
        next = defaults.object(forKey:"next") as? Date
        summary = defaults.string(forKey:"summary") ?? ""
        if let url = defaults.url(forKey:"recovery"), FileManager.default.fileExists(atPath:url.path) { recovery = url }
        checkLogin()
    }
    func checkLogin() {
        login = SMAppService.mainApp.status == .enabled
        loginHint = SMAppService.mainApp.status == .requiresApproval ? "请在系统设置的登录项中允许澄空" : ""
    }
    func changeLogin(_ on: Bool) {
        do {
            if on { try SMAppService.mainApp.register() } else { try SMAppService.mainApp.unregister() }
            checkLogin()
        } catch { checkLogin(); loginHint = "请在系统设置中管理登录项" }
    }
    func toggle(_ source: Source) {
        if enabled.contains(source) { enabled.remove(source) } else { enabled.insert(source) }
        if enabled.isEmpty { schedule(false) }
        defaults.set(enabled.map(\.rawValue),forKey:"sources")
    }
    func schedule(_ on: Bool) {
        auto = on && !enabled.isEmpty
        defaults.set(enabled.map(\.rawValue),forKey:"sources")
        defaults.set(auto, forKey:"auto")
        next = auto ? Calendar.current.date(byAdding:.day,value:7,to:Date()) : nil
        defaults.set(next, forKey:"next")
    }
    func setPeriod(_ value: Int) {
        period = value
        defaults.set(value,forKey:"period")
        start()
    }
    func setLights(_ value: Bool) {
        lights = value
        defaults.set(value,forKey:"lights")
    }
    func tick() {
        guard auto, !busy, !visible, let next, next <= Date() else { return }
        start(weekly:true)
    }
    func start(manual: Bool = false, weekly: Bool = false, reviewed:ReviewItem? = nil) {
        guard !busy else { return }
        feedback = ""
        reviewStatus = ""
        busy = true
        cleaning = manual || weekly || reviewed != nil
        let engine = Engine(days:period)
        let chosen = enabled
        let snapshot = manual ? selected : []
        Task {
            let (newReport,outcome,disk,large,message) = await Task.detached(priority:.utility) { () -> (Report,Outcome?,String,[ReviewItem]?,String?) in
                let message = reviewed.map { engine.moveReviewed($0,inUse:xcodeInUse) }
                var result: Outcome?
                if manual || weekly {
                    let copy = weekly ? engine.scan(blocked:activeSources()).chosen(chosen) : snapshot
                    result = engine.collect(copy,running:running)
                }
                let newReport = engine.scan(blocked:activeSources())
                let info = try? FileManager.default.attributesOfFileSystem(forPath:engine.home.path)
                let disk = (info?[.systemFreeSize] as? NSNumber).map {sizeText($0.int64Value)} ?? "—"
                return (newReport,result,disk,weekly ? nil : engine.reviewItems(),message)
            }.value
            if let outcome {
                let prefix = weekly ? "自动清理" : "手动清理"
                let date = Date().formatted(.dateTime.month().day().hour().minute())
                if outcome.failed {
                    summary = date + " · 清理中断，请检查暂存目录"
                    if let url = outcome.recovery { recovery = url; defaults.set(url,forKey:"recovery") }
                    schedule(false)
                } else {
                    summary = date + " · " + prefix + " · " + (outcome.bytes == 0 ? "未移动文件" : "已移入废纸篓 " + sizeText(outcome.bytes))
                    if outcome.skipped > 0 { summary += " · 跳过 \(outcome.skipped) 组" }
                    if weekly { schedule(true) }
                }
                feedback = summary
                defaults.set(summary,forKey:"summary")
            }
            if let large { reviews = large }
            if let message { reviewStatus = message }
            free = disk
            report = newReport
            stamp = Date()
            busy = false
            cleaning = false
        }
    }
}
