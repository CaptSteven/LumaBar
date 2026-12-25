import Foundation
import Darwin

enum Source: String, CaseIterable, Identifiable, Sendable {
    case npm = "npm", code = "VS Code", chrome = "Chrome", claude = "Claude", gravity = "Antigravity", pip = "pip", brew = "Homebrew"
    var bundle: String? {
        switch self {
        case .code: "com.microsoft.VSCode"
        case .chrome: "com.google.Chrome"
        case .claude: "com.anthropic.claudefordesktop"
        case .gravity: "com.google.antigravity"
        default: nil
        }
    }
    var id: Self { self }
    var label: String {
        switch self {
        case .npm: "依赖包下载缓存"
        case .code: "扩展安装包与代码缓存"
        case .claude, .gravity, .chrome: "网页与脚本缓存"
        case .pip: "Python 下载缓存"
        case .brew: "安装包缓存"
        }
    }
    var icon: String {
        switch self {
        case .chrome: "globe"
        case .npm: "shippingbox.fill"
        case .code: "chevron.left.forwardslash.chevron.right"
        case .claude: "asterisk"
        case .gravity: "point.3.connected.trianglepath.dotted"
        case .pip: "shippingbox"
        case .brew: "arrow.down.app"
        }
    }
}

struct Entry: Equatable, Sendable {
    let path: String
    let inode: UInt64
    let bytes: Int64
    let sec: Int, nanos: Int
}

struct Batch: Sendable, Equatable {
    let source: Source
    let entries: [Entry]
    var bytes: Int64 { entries.reduce(0) { $0 + $1.bytes } }
}

struct Report: Sendable {
    var batches = [Batch]()
    var blocked = Set<Source>()
    var unavailable = Set<Source>()
    func chosen(_ sources: Set<Source>) -> [Batch] { batches.filter { sources.contains($0.source) && !blocked.contains($0.source) }
    }
    func bytes(_ source: Source) -> Int64 { batches.lazy.filter { $0.source == source }.reduce(0) { $0 + $1.bytes } }
}

struct Outcome: Sendable {
    var bytes: Int64 = 0
    var skipped = 0
    var recovery: URL?
    var failed = false
}

struct Engine: Sendable {
    let home: URL
    let days: Int
    private var fm: FileManager { .default }
    init(home: URL = FileManager.default.homeDirectoryForCurrentUser, days: Int) {
        self.home = home.standardizedFileURL
        self.days = [7,14,30].contains(days) ? days : 30
    }
    // Check every parent, including Library and Caches. Never descend through links.
    func folder(_ path: String) -> URL? {
        var dir = home
        for part in path.split(separator: "/") {
            guard part != ".", part != ".." else { return nil }
            dir.appendPathComponent(String(part))
            var info = stat()
            guard lstat(dir.path, &info) == 0, (info.st_mode & S_IFMT) == S_IFDIR,
                  info.st_uid == getuid() else { return nil }
        }
        return dir
    }
    private func read(_ path: String, cutoff: Int) -> Entry? {
        let url = home.appendingPathComponent(path)
        var s = stat()
        guard lstat(url.path,&s) == 0, s.st_mode & S_IFMT == S_IFREG,
              s.st_nlink == 1, s.st_uid == getuid(), s.st_size > 0,
              max(s.st_mtimespec.tv_sec, s.st_birthtimespec.tv_sec, s.st_atimespec.tv_sec) < cutoff
        else { return nil }
        return Entry(path: path, inode: s.st_ino, bytes: s.st_size, sec: s.st_mtimespec.tv_sec, nanos: s.st_mtimespec.tv_nsec)
    }
    private func hex(_ name: String, _ length: Int) -> Bool {
        name.utf8.count == length && name.utf8.allSatisfy { (48...57).contains($0) || (97...102).contains($0) }
    }

    func scan(blocked: Set<Source> = [], now: Date = Date()) -> Report {
        var result = Report(blocked: blocked)
        let cutoff = Int(now.timeIntervalSince1970) - days * 86400
        func list(_ dir: String, _ source: Source) -> [String] {
            guard let url = folder(dir) else {
                if fm.fileExists(atPath: home.appendingPathComponent(dir).path) { result.unavailable.insert(source) }
                return []
            }
            do { return try fm.contentsOfDirectory(atPath: url.path) }
            catch { result.unavailable.insert(source); return [] }
        }
        func add(_ source: Source, _ paths: [String]) {
            let entries = paths.compactMap { read($0, cutoff: cutoff) }
            if entries.count == paths.count && !entries.isEmpty {
                result.batches.append(Batch(source: source, entries: entries))
            }
        }
        let brew = "Library/Caches/Homebrew/downloads"
        for file in list(brew,.brew) {
            guard hex(String(file.prefix(64)),64), file.dropFirst(64).hasPrefix("--"),
                  [".dmg",".pkg",".zip",".tar.gz",".tar.xz",".tar.bz2",".tar.zst"].contains(where: file.hasSuffix) else { continue }
            add(.brew, [brew + "/" + file])
        }
        func pip(_ base: String, _ prefix: String) {
            let files = list(base,.pip)
            if prefix.count < 5 {
                for leaf in files where hex(leaf,1) { pip(base + "/" + leaf, prefix + leaf) }
            } else {
                let names = Set(files)
                for name in files where hex(name,56) && name.hasPrefix(prefix) && names.contains(name + ".body") {
                    let path = base + "/" + name
                    add(.pip, [path,path + ".body"])
                }
            }
        }
        pip("Library/Caches/pip/http-v2","")
        let npm = ".npm/_cacache"
        let content = npm + "/content-v2/sha512"
        for a in list(content,.npm) where hex(a,2) {
            for b in list(content + "/" + a,.npm) where hex(b,2) {
                let dir = content + "/" + a + "/" + b
                for name in list(dir,.npm) where hex(name,124) { add(.npm,[dir + "/" + name]) }
            }
        }
        for name in list(npm + "/tmp",.npm) where UUID(uuidString:name) != nil {
            add(.npm,[npm + "/tmp/" + name])
        }
        func webCache(_ source: Source, _ dir: String) {
            let files = Set(list(dir,source))
            for file in files where file.hasSuffix("_0") && hex(String(file.dropLast(2)),16) {
                let key = String(file.dropLast(2))
                let paths = ["_0","_1","_s"].map {key + $0}.filter(files.contains).map { dir + "/" + $0 }
                add(source,paths)
            }
        }
        func browser(_ source: Source, _ dir: String) {
            for suffix in ["/Cache/Cache_Data","/Cache.noindex/Cache_Data","/Code Cache/js","/Code Cache/wasm"] {
                if suffix == "/Cache/Cache_Data", folder(dir + "/Cache.noindex") != nil { continue }
                webCache(source,dir + suffix)
            }
        }
        let chrome = "Library/Caches/Google/Chrome"
        for profile in list(chrome,.chrome) where profile == "Default" ||
            (profile.hasPrefix("Profile ") && Int(profile.dropFirst(8)) != nil) {
            browser(.chrome,chrome + "/" + profile)
        }
        let support = "Library/Application Support/"
        browser(.claude,support + "Claude")
        browser(.claude,support + "Claude-3p")
        browser(.gravity,support + "antigravity")
        browser(.code,support + "Code")
        let code = support + "Code/CachedData"
        for build in list(code,.code) where hex(build,40) {
            webCache(.code,code + "/" + build + "/chrome/js")
            webCache(.code,code + "/" + build + "/chrome/wasm")
        }
        let vsix = support + "Code/CachedExtensionVSIXs"
        let pattern = #"^[a-zA-Z0-9_-]+\.[a-zA-Z0-9_.-]+-[0-9]+\.[0-9]+\.[0-9]+(?:-[a-zA-Z0-9_-]+)?$"#
        for name in list(vsix,.code) where name.range(of:pattern,options:.regularExpression) != nil {
            add(.code,[vsix + "/" + name])
        }
        return result
    }

    // Only accept entries that are still eligible and identical to the preview.
    func collect(_ preview: [Batch], running: (Source) -> Bool,
                 trash: (URL) throws -> Void = { try FileManager.default.trashItem(at: $0, resultingItemURL: nil) }) -> Outcome {
        var outcome = Outcome()
        let live = scan(blocked:Set(Source.allCases.filter(running)))
        let current = Dictionary(uniqueKeysWithValues: live.chosen(Set(Source.allCases)).map { ($0.entries[0].path, $0) })
        let base = "Library/Application Support/LumaBar"
        let name = "澄空 " + Date().formatted(.iso8601.year().month().day().dateSeparator(.dash)) + " " + UUID().uuidString.prefix(6)
        let stage = base + "/" + name
        let dest = home.appendingPathComponent(stage)
        let cutoff = Int(Date().timeIntervalSince1970) - days * 86400
        var staged = false
        do {
            guard folder("Library/Application Support") != nil else { throw CocoaError(.fileWriteNoPermission) }
            for group in preview {
                guard let first = group.entries.first, current[first.path] == group,
                      !running(group.source) else { outcome.skipped += 1; continue }
                for file in group.entries {
                    let parent = (file.path as NSString).deletingLastPathComponent
                    guard folder(parent) != nil, read(file.path,cutoff: cutoff) == file else { outcome.skipped += 1; break }
                    if !staged {
                        if folder(base) == nil { try fm.createDirectory(at: home.appendingPathComponent(base),withIntermediateDirectories: false) }
                        guard folder(base) != nil else { throw CocoaError(.fileWriteNoPermission) }
                        try fm.createDirectory(at: dest, withIntermediateDirectories: false)
                        staged = true
                    }
                    let target = dest.appendingPathComponent(file.path)
                    try fm.createDirectory(at: target.deletingLastPathComponent(),withIntermediateDirectories: true)
                    guard folder(stage + "/" + parent) != nil else { throw CocoaError(.fileWriteNoPermission) }
                    try fm.moveItem(at: home.appendingPathComponent(file.path), to: target)
                    outcome.bytes += file.bytes
                }
            }
            if staged { try trash(dest) }
        } catch {
            outcome.failed = true
            if staged { outcome.recovery = dest }
        }
        return outcome
    }
}
