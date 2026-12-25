import Foundation
import Darwin

// Deliberately separate from Source, Report and the weekly job.
struct ReviewItem: Identifiable, Sendable, Equatable {
    enum Kind: Sendable { case phone, watch, modules }
    let url: URL
    let kind: Kind
    let bytes: Int64
    let snapshot: [Entry]
    var id: String { url.path }
    var name: String {
        if kind == .modules {
            return url.lastPathComponent == "ModuleCache.noindex" ? "模块缓存" : "预编译 SDK 模块"
        }
        return url.lastPathComponent
    }
    var icon: String {
        switch kind { case .phone: "iphone"; case .watch: "applewatch"; case .modules: "hammer" }
    }
    var note: String {
        kind == .modules ? "下次编译时会重建，首次构建可能较慢。请先退出 Xcode 并结束命令行构建。" :
            "用于真机调试和解析崩溃报告。清理后可能需要重新连接对应系统版本的设备才能恢复。仍在调试或需要旧版符号时，建议保留。"
    }
}

extension Engine {
    private func candidates() -> [(URL,ReviewItem.Kind)] {
        var list: [(URL,ReviewItem.Kind)] = []
        let base = "Library/Developer/Xcode/"
        for name in ["SDKExplicitPrecompiledModules","ModuleCache.noindex"] {
            if let url = folder(base + "DerivedData/" + name) { list.append((url,.modules)) }
        }
        let kinds: [(String,ReviewItem.Kind)] = [("iOS DeviceSupport",.phone),("watchOS DeviceSupport",.watch)]
        for (platform,kind) in kinds {
            let parent = base + platform
            guard let dir = folder(parent), let names = try? FileManager.default.contentsOfDirectory(atPath:dir.path) else { continue }
            for name in names {
                let path = parent + "/" + name
                guard !name.hasPrefix("."), name.contains(" ("), name.contains(")"),
                      let root = folder(path) else { continue }
                let version = kind == .phone ? path + "/arm64e" : path
                guard folder(version + "/Symbols") != nil else { continue }
                var info = stat()
                let marker = home.appendingPathComponent(version + "/.finalized")
                guard lstat(marker.path,&info) == 0, info.st_mode & S_IFMT == S_IFREG else { continue }
                list.append((root,kind))
            }
        }
        return list
    }
    private func inspect(_ url: URL, kind: ReviewItem.Kind) -> ReviewItem? {
        var size: Int64 = 0, records = [Entry]()
        var top = stat()
        guard lstat(url.path,&top) == 0, top.st_mode & S_IFMT == S_IFDIR else { return nil }
        func visit(_ dir: URL) throws {
            for file in try FileManager.default.contentsOfDirectory(at:dir,includingPropertiesForKeys:nil) {
                var info = stat()
                guard lstat(file.path,&info) == 0, info.st_dev == top.st_dev else { throw CocoaError(.fileReadUnknown) }
                if info.st_mode & S_IFMT == S_IFDIR { try visit(file) }
                if info.st_mode & S_IFMT == S_IFREG { size += info.st_blocks * 512 }
                records.append(Entry(path:file.path,inode:info.st_ino,bytes:info.st_size,sec:info.st_ctimespec.tv_sec,nanos:info.st_ctimespec.tv_nsec))
            }
        }
        do { try visit(url) } catch { return nil }
        guard size > 0 else { return nil }
        records.append(Entry(path:url.path,inode:top.st_ino,bytes:top.st_size,sec:top.st_ctimespec.tv_sec,nanos:top.st_ctimespec.tv_nsec))
        return ReviewItem(url:url,kind:kind,bytes:size,snapshot:records.sorted { $0.path < $1.path })
    }
    func reviewItems() -> [ReviewItem] {
        candidates().compactMap { inspect($0.0,kind:$0.1) }.sorted { $0.bytes > $1.bytes }
    }
    func moveReviewed(_ item:ReviewItem, inUse: () -> Bool,
                      trash: (URL) throws -> Void = { try FileManager.default.trashItem(at:$0,resultingItemURL:nil) }) -> String {
        guard !inUse() else { return "请先退出 Xcode 并结束构建" }
        guard candidates().contains(where: { $0.0 == item.url && $0.1 == item.kind }),
              inspect(item.url,kind:item.kind) == item, !inUse() else { return "目录已变化或正在使用，未移动" }
        do {
            try trash(item.url)
            return "已移入废纸篓 · " + item.name
        } catch { return "无法移入废纸篓，请检查文件权限" }
    }
}
