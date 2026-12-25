import Foundation
import Darwin

@main enum Checks {
    static func main() throws {
        let fm = FileManager.default
        let root = fm.temporaryDirectory.resolvingSymlinksInPath().appendingPathComponent(UUID().uuidString)
        try fm.createDirectory(at: root.appendingPathComponent("Library/Application Support"),withIntermediateDirectories: true)
        defer { try? fm.removeItem(at: root) }
        func fixture(_ path:String, old:Bool = true) throws -> URL {
            let file = root.appendingPathComponent(path)
            try fm.createDirectory(at:file.deletingLastPathComponent(),withIntermediateDirectories: true)
            try Data("cache".utf8).write(to:file)
            if old {
                let date = Date().addingTimeInterval(-10*86400)
                try fm.setAttributes([.creationDate:date, .modificationDate:date],ofItemAtPath:file.path)
                let t = timeval(tv_sec:Int(date.timeIntervalSince1970),tv_usec:0)
                precondition(utimes(file.path,[t,t]) == 0)
            }
            return file
        }
        let prefix = "Library/Caches/Homebrew/downloads/" + String(repeating:"a",count:64) + "--"
        let brew = try fixture(prefix + "ok.pkg")
        let fresh = try fixture(prefix + "fresh.pkg", old:false)
        let unknown = try fixture(prefix + "mine.band")
        let music = try fixture("Music/GarageBand/song.band/projectData")
        try fm.createSymbolicLink(at:root.appendingPathComponent(prefix + "link.pkg"),withDestinationURL:music)
        let linked = try fixture(prefix + "hard.pkg")
        try fm.linkItem(at:linked,to:root.appendingPathComponent("extra"))
        let pip = "Library/Caches/pip/http-v2/b/b/b/b/b/" + String(repeating:"b",count:56)
        let body = try fixture(pip + ".body")
        _ = try fixture(pip)
        let chrome = try fixture("Library/Caches/Google/Chrome/Default/Cache/Cache_Data/1234567890abcdef_0")
        let fake = try fixture("Music/GarageBand/song.band/Cache/Cache_Data/abcdef1234567890_0")
        try fm.createSymbolicLink(at:root.appendingPathComponent("Library/Caches/Google/Chrome/Profile 1"),withDestinationURL:root.appendingPathComponent("Music/GarageBand/song.band"))
        let engine = Engine(home:root,days:7)
        let preview = engine.scan()
        precondition(preview.batches.count == 3)
        precondition(Engine(home:root,days:14).scan().batches.isEmpty)
        precondition(engine.scan(blocked:[.chrome]).chosen(Set(Source.allCases)).count == 2)
        try Data("changed".utf8).write(to:body)
        let target = root.appendingPathComponent("mockTrash")
        let result = engine.collect(preview.batches,running:{$0 == .chrome},trash:{try fm.moveItem(at:$0,to:target)})
        precondition(!result.failed && result.bytes == 5 && result.skipped == 2)
        precondition(!fm.fileExists(atPath:brew.path) && fm.fileExists(atPath:target.appendingPathComponent(prefix+"ok.pkg").path))
        for p in [fresh,unknown,music,body,linked,chrome,fake] {precondition(fm.fileExists(atPath:p.path))}
        let fail = engine.collect(preview.chosen([.chrome]),running:{_ in false},trash:{_ in throw CocoaError(.fileWriteNoPermission)})
        precondition(fail.failed && fail.recovery != nil && fm.fileExists(atPath:fail.recovery!.path))
        let hash = String(repeating:"c",count:124)
        let npm = try fixture(".npm/_cacache/content-v2/sha512/cc/dd/" + hash)
        _ = try fixture(".npm/_cacache/content-v2/sha512/cc/dd/" + hash + ".band")
        let code = try fixture("Library/Application Support/Code/CachedExtensionVSIXs/demo.test-1.2.3-darwin-arm64")
        _ = try fixture("Library/Application Support/Code/User/important.txt")
        _ = try fixture("Library/Application Support/Code/CachedExtensionVSIXs/demo.test-1.2.3.band")
        _ = try fixture("Library/Caches/Google/Chrome/Default/Code Cache/js/1111222233334444_0")
        _ = try fixture("Library/Application Support/Claude/Cache.noindex/Cache_Data/1111222233334444_0")
        _ = try fixture("Library/Application Support/antigravity/Cache/Cache_Data/1111222233334444_0")
        let newReport = engine.scan(blocked:[.code,.claude])
        precondition(newReport.bytes(.npm) == 5 && newReport.bytes(.code) == 5 && newReport.bytes(.chrome) == 5)
        precondition(newReport.bytes(.claude) == 5 && newReport.bytes(.gravity) == 5)
        precondition(newReport.chosen([.code,.claude]).isEmpty)
        let switchApp = engine.collect(newReport.chosen([.gravity]),running:{$0 == .gravity},trash:{_ in fatalError("active")})
        precondition(switchApp.skipped == 1)
        let dir = "Library/Developer/Xcode/"
        let module = try fixture(dir + "DerivedData/ModuleCache.noindex/1.pcm")
        _ = try fixture(dir + "DerivedData/myapp/project.txt")
        _ = try fixture(dir + "Archives/build.xcarchive/app")
        _ = try fixture(dir + "iOS DeviceSupport/partial (1)/arm64e/Symbols/data")
        _ = try fixture(dir + "watchOS DeviceSupport/26 (1) universal/Symbols/data")
        _ = try fixture(dir + "watchOS DeviceSupport/26 (1) universal/.finalized")
        try fm.createSymbolicLink(at:root.appendingPathComponent(dir+"DerivedData/SDKExplicitPrecompiledModules"),withDestinationURL:music.deletingLastPathComponent())
        let items = engine.reviewItems()
        precondition(items.count == 2)
        let item = items.first { $0.kind == .modules }!
        _ = engine.moveReviewed(item,inUse:{true},trash:{_ in fatalError("active build")})
        try Data("changed".utf8).write(to:module)
        _ = engine.moveReviewed(item,inUse:{false},trash:{_ in fatalError("mutated")})
        let mod = engine.reviewItems().first { $0.kind == .modules }!
        _ = engine.moveReviewed(mod,inUse:{false},trash:{try fm.moveItem(at:$0,to:target.appendingPathComponent("test"))})
        precondition(engine.reviewItems().count == 1 && fm.fileExists(atPath:target.appendingPathComponent("test/1.pcm").path))
        precondition(fm.fileExists(atPath:music.path) && fm.fileExists(atPath:npm.path) && fm.fileExists(atPath:code.path))
        print("PASS: extra sources, active apps, Xcode allowlist, partial symbols, build lock, changes since review, isolated directory move")
        print("PASS: age, allowlist, hard links, symlinks, revalidation, active Chrome, paired files, staging, recovery")
    }
}
