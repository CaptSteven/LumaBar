import SwiftUI
@main @MainActor enum Preview {
    static func main() throws {
        let app = NSApplication.shared
        app.setActivationPolicy(.prohibited)
        app.finishLaunching()
        let m = Model()
        // Use the real views with illustrative data. Do not scan the host for public screenshots.
        m.enabled = Set(Source.allCases)
        m.period = 7
        m.auto = false
        m.lights = true
        m.login = false
        m.recovery = nil
        m.loginHint = ""
        m.summary = ""
        m.next = nil
        let sizes: [(Source, Int64)] = [
            (.npm, 680), (.code, 420), (.chrome, 540), (.claude, 96),
            (.gravity, 85), (.pip, 230), (.brew, 310)
        ]
        m.report = Report(batches: sizes.map { source, mb in
            Batch(source: source, entries: [
                Entry(path: "Demo/" + source.rawValue, inode: 1, bytes: mb * 1_000_000, sec: 0, nanos: 0)
            ])
        }, blocked: [.chrome, .claude])
        let example = URL(fileURLWithPath: NSHomeDirectory()).appendingPathComponent("Library/Developer/Xcode")
        func folder(_ path: String, _ kind: ReviewItem.Kind, _ mb: Int64) -> ReviewItem {
            ReviewItem(url: example.appendingPathComponent(path), kind: kind, bytes: mb * 1_000_000, snapshot: [])
        }
        m.reviews = [
            folder("iOS DeviceSupport/iPhone 26.0 (Demo)", .phone, 6200),
            folder("watchOS DeviceSupport/watchOS 26.0 (Demo)", .watch, 2300),
            folder("DerivedData/SDKExplicitPrecompiledModules", .modules, 840),
            folder("DerivedData/ModuleCache.noindex", .modules, 660)
        ]
        m.free = "128 GB"
        m.stamp = Calendar.current.date(bySettingHour: 9, minute: 41, second: 0, of: Date())
        let view = NSHostingView(rootView:Panel(model:m))
        let window = NSWindow(contentRect:NSRect(x:0,y:0,width:390,height:608),styleMask:[.borderless],backing:.buffered,defer:false)
        window.appearance = NSAppearance(named:.darkAqua)
        window.contentView = view
        for (name,page) in [("preview",Page.home),("settings",Page.settings),("review",Page.confirm),("weekly",Page.schedule),("details",Page.details(.npm)),("large",Page.home),("single",m.reviews.first.map(Page.inspect) ?? Page.home)] {
            m.deep = name == "large" || name == "single"
            m.page = page
            RunLoop.main.run(until:Date().addingTimeInterval(0.2))
            view.layoutSubtreeIfNeeded()
            let bitmap = view.bitmapImageRepForCachingDisplay(in:view.bounds)!
            view.cacheDisplay(in:view.bounds,to:bitmap)
            try bitmap.representation(using:.png,properties:[:])!.write(to:URL(fileURLWithPath:"build/"+name+".png"))
        }
        let icon = ZStack {
            RoundedRectangle(cornerRadius:105,style:.continuous)
                .fill(LinearGradient(colors:[Color.ice,Color.sky,Color.iris],startPoint:.topLeading,endPoint:.bottomTrailing))
            RoundedRectangle(cornerRadius:104,style:.continuous)
                .fill(RadialGradient(colors:[Color(red:0.08,green:0.27,blue:0.53),Color.deep],center:.center,startRadius:30,endRadius:290)).padding(4)
            Aurora(moving:false,fast:false).frame(width:140,height:140).scaleEffect(2.83)
        }.frame(width:414,height:414).shadow(color:.black.opacity(0.2),radius:6,y:6).frame(width:512,height:512)
        let renderer = ImageRenderer(content:icon)
        renderer.scale = 2
        let img = NSBitmapImageRep(cgImage:renderer.cgImage!)
        try img.representation(using:.png,properties:[:])!.write(to:URL(fileURLWithPath:"build/art.png"))
    }
}
