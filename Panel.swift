import SwiftUI
import ServiceManagement

struct Panel: View {
    @ObservedObject var model: Model
    @Environment(\.accessibilityReduceMotion) var reduceMotion
    var moving: Bool { model.visible && model.lights && !reduceMotion }
    var title: String {
        switch model.page {
        case .home: "澄空"
        case .settings: "偏好设置"
        case .details(let source): source.rawValue
        case .confirm: "确认清理"
        case .schedule: "每周自动清理"
        case .inspect: "复核 Xcode 目录"
        }
    }
    func navigate(_ page: Page) {
        withAnimation(reduceMotion ? nil : .easeInOut(duration:0.18)) { model.page = page }
    }
    func tool(_ symbol:String, _ name:String, action:@escaping () -> Void) -> some View {
        Button(action:action) {
            Image(systemName:symbol).font(.system(size:14,weight:.medium)).frame(width:25,height:25)
        }.buttonStyle(LiquidButton()).help(name).accessibilityLabel(name)
    }
    func primary(_ label:String, icon:String, action:@escaping () -> Void) -> some View {
        Button(action:action) {
            HStack(spacing:7) {
                Image(systemName:icon)
                Text(label)
            }.font(.system(size:14,weight:.semibold)).frame(maxWidth:.infinity,minHeight:32)
        }.buttonStyle(LiquidButton(prominent:true))
    }
    var header: some View {
        HStack(spacing:10) {
            if model.page == .home {
                Image(systemName:"sparkles").font(.system(size:19,weight:.semibold)).foregroundStyle(Color.ice)
            } else { tool("chevron.left","返回") { navigate(.home) } }
            Text(title).font(.system(size:18,weight:.semibold))
            Spacer()
            if model.page == .home {
                HStack(spacing:6) {
                    Circle().fill(model.busy ? Color.sky : Color.ice).frame(width:6,height:6)
                    Text(model.status).font(.system(size:11)).foregroundStyle(Color.mist)
                }
                tool("slider.horizontal.3","偏好设置") { model.checkLogin(); navigate(.settings) }
            }
        }.frame(height:34)
    }
    var hero: some View {
        let amount = sizeText(model.deep ? model.reviewTotal : model.total).components(separatedBy:" ")
        return HStack(spacing:0) {
            VStack(alignment:.leading,spacing:7) {
                Text(model.deep ? "待复核占用" : "已选可清理").font(.system(size:13,weight:.medium)).foregroundStyle(Color.mist)
                HStack(alignment:.firstTextBaseline,spacing:5) {
                    Text(model.stamp == nil ? "—" : amount[0])
                        .font(.system(size:51,weight:.medium,design:.rounded)).tracking(-1.8)
                        .contentTransition(.numericText())
                    Text(amount[1]).font(.system(size:20,weight:.medium,design:.rounded)).foregroundStyle(Color.ice)
                }.lineLimit(1).minimumScaleFactor(0.65)
                Label("磁盘可用 " + model.free,systemImage:"internaldrive").font(.system(size:12)).foregroundStyle(Color.mist)
            }.frame(maxWidth:.infinity,alignment:.leading)
            Aurora(moving:moving,fast:model.busy).frame(width:126,height:126)
        }.padding(.leading,4).frame(height:127)
    }
    func row(_ s:Source) -> some View {
        let selected = model.enabled.contains(s)
        let locked = model.report.blocked.contains(s)
        let size = sizeText(model.report.bytes(s))
        let tone:Color = [.chrome,.code].contains(s) ? .sky : ([.pip,.gravity].contains(s) ? .iris : (s == .claude ? .orange : .ice))
        return HStack(spacing:11) {
            Button { model.toggle(s) } label:{
                Image(systemName:selected ? "checkmark.circle.fill" : "circle")
                    .symbolRenderingMode(.palette).foregroundStyle(selected ? Color.deep : Color.mist,locked ? Color.mist.opacity(0.64) : Color.ice)
                    .font(.system(size:18)).frame(width:19,height:22)
            }.buttonStyle(.plain).disabled(model.busy)
                .accessibilityLabel((selected ? "取消选择 " : "选择 ") + s.rawValue)
            Button { navigate(.details(s)) } label:{
                HStack(spacing:11) {
                    Image(systemName:s.icon).font(.system(size:16,weight:.medium))
                        .foregroundStyle(tone).frame(width:32,height:32)
                        .background(tone.opacity(0.14),in:.rect(cornerRadius:10))
                    VStack(alignment:.leading,spacing:2) {
                        Text(s.rawValue).font(.system(size:13,weight:.semibold))
                        Text(locked ? "退出后重新扫描" : model.report.unavailable.contains(s) ? "部分目录不可读" : s.label)
                            .foregroundStyle(Color.mist).font(.system(size:11))
                    }
                    Spacer(minLength:1)
                    if locked { Image(systemName:"lock.fill").font(.system(size:10)).foregroundStyle(Color.mist) }
                    Text(model.stamp == nil ? "—" : size).foregroundStyle(locked ? Color.mist : .white).font(.system(size:13,weight:.medium,design:.rounded)).monospacedDigit()
                    Image(systemName:"chevron.right").font(.system(size:10,weight:.bold)).foregroundStyle(Color.mist)
                }.contentShape(Rectangle())
            }.buttonStyle(.plain).disabled(model.busy)
        }.padding(.horizontal,14).frame(height:49)
    }
    var tabs: some View {
        HStack(spacing:3) {
            ForEach([false,true],id:\.self) { isDeep in
                Button {
                    withAnimation(reduceMotion ? nil : .snappy(duration:0.23)) { model.deep = isDeep }
                } label: {
                    HStack(spacing:5) {
                        Text(isDeep ? "Xcode 复核" : "日常缓存")
                        if isDeep && model.reviewTotal > 0 {
                            Text(sizeText(model.reviewTotal)).font(.system(size:11,weight:.medium,design:.rounded)).foregroundStyle(Color.ice)
                        }
                    }.font(.system(size:12,weight:.semibold)).frame(maxWidth:.infinity,minHeight:29)
                    .background {
                        if model.deep == isDeep {
                            Capsule().fill(.white.opacity(0.14))
                                .overlay { Capsule().strokeBorder(.white.opacity(0.17),lineWidth:0.7) }
                                .glassEffect(.clear.interactive(),in:.capsule).clipShape(.capsule)
                        }
                    }.contentShape(.capsule)
                }.buttonStyle(.plain)
            }
        }.padding(3).background(.black.opacity(0.21),in:.capsule)
    }
    var daily: some View {
        let sizes = Dictionary(uniqueKeysWithValues:Source.allCases.map { ($0,model.report.bytes($0)) })
        let order = Source.allCases.sorted { a,b in
            if model.report.blocked.contains(a) != model.report.blocked.contains(b) { return !model.report.blocked.contains(a) }
            return sizes[a]! > sizes[b]!
        }
        let sorted = order.filter { sizes[$0]! > 0 } + order.filter { sizes[$0]! == 0 }
        return VStack(spacing:11) {
            ScrollView {
                VStack(spacing:0) {
                    ForEach(sorted) { s in
                        row(s)
                        if s != sorted.last { Divider().padding(.leading,54) }
                    }
                }
            }.frame(height:199).clipShape(.rect(cornerRadius:19)).modifier(Frost())
            HStack {
                Image(systemName:"calendar.badge.clock").foregroundStyle(Color.mist)
                Text("每周自动清理")
                Spacer()
                Toggle("每周自动清理",isOn:Binding(get:{model.auto},set:{ on in
                    if on {navigate(.schedule)} else {model.schedule(false)}
                })).labelsHidden().toggleStyle(.switch).controlSize(.small).disabled(model.busy || model.enabled.isEmpty)
            }.padding(.horizontal,5).frame(height:27)
            HStack(spacing:12) {
                refreshButton
                primary(model.cleaning ? "清理中…" : "查看并清理", icon:"sparkles") { navigate(.confirm) }
                    .disabled(model.busy || model.total == 0)
            }
            Group {
                if let recovery = model.recovery {
                    Button("清理中断 · 打开暂存文件夹") { NSWorkspace.shared.open(recovery) }.buttonStyle(.link)
                } else if !model.feedback.isEmpty {
                    Text(model.feedback).lineLimit(1).minimumScaleFactor(0.8)
                } else {
                    Text(model.auto ? "每周处理已选类别 · 运行中的应用会跳过" : "仅扫描预览 · 确认后移入废纸篓")
                }
            }.font(.system(size:11)).foregroundStyle(Color.mist).frame(height:15)
        }
    }
    var refreshButton:some View {
        Button { model.start() } label: {
            Image(systemName:"arrow.clockwise").font(.system(size:16,weight:.semibold))
                .symbolEffect(.rotate, isActive:model.busy && !reduceMotion).frame(width:36,height:36)
        }.buttonStyle(LiquidButton()).help("重新扫描").accessibilityLabel("重新扫描").disabled(model.busy)
    }
    var large:some View {
        VStack(spacing:12) {
            ScrollView {
                VStack(spacing:0) {
                    ForEach(model.reviews) { item in
                        Button { navigate(.inspect(item)) } label: {
                            HStack(spacing:10) {
                                Image(systemName:item.icon).font(.system(size:17)).foregroundStyle(Color.ice).frame(width:24)
                                VStack(alignment:.leading,spacing:2) {
                                    Text(item.name).font(.system(size:12,weight:.semibold)).lineLimit(1).minimumScaleFactor(0.82)
                                    Text(item.kind == .modules ? "可重建的编译缓存" : item.kind == .watch ? "watchOS 调试符号" : "iOS 调试符号").font(.caption).foregroundStyle(Color.mist)
                                }
                                Spacer(minLength:0)
                                Text(sizeText(item.bytes)).font(.system(size:13,weight:.medium,design:.rounded)).fixedSize()
                                Image(systemName:"chevron.right").font(.caption).foregroundStyle(Color.mist)
                            }.padding(.horizontal,14).frame(height:49).contentShape(Rectangle())
                        }.buttonStyle(.plain).disabled(model.busy)
                        if item.id != model.reviews.last?.id { Divider().padding(.leading,45) }
                    }
                }
            }.frame(height:250).overlay {
                if model.reviews.isEmpty { Text(model.busy ? "正在扫描…" : "没有找到可复核目录").foregroundStyle(Color.mist) }
            }.clipShape(.rect(cornerRadius:19)).modifier(Frost())
            HStack(spacing:12) {
                refreshButton
                Text(model.reviewStatus.isEmpty ? "点选单个目录查看用途和清理影响。\n调试符号建议按需保留。" : model.reviewStatus)
                    .font(.system(size:12)).lineSpacing(3).foregroundStyle(Color.mist)
                Spacer()
            }
        }
    }
    var home: some View {
        VStack(spacing:11) {
            hero
            tabs
            HStack {
                Text(model.deep ? "按目录逐项确认" : "至少 \(model.period) 天未使用").fontWeight(.medium)
                Spacer()
                Text(model.deep ? "不参与自动清理" : "共 \(Source.allCases.count) 类 · 可滚动查看")
            }.font(.system(size:11)).foregroundStyle(Color.mist).padding(.horizontal,5)
            if model.deep { large } else { daily }
        }
    }
    func inspect(_ item:ReviewItem) -> some View {
        VStack(spacing:18) {
            Spacer()
            Image(systemName:item.icon).font(.system(size:39,weight:.light)).foregroundStyle(Color.ice)
            Text(item.name).font(.headline)
            Text(sizeText(item.bytes)).font(.system(size:36,weight:.medium,design:.rounded))
            VStack(alignment:.leading,spacing:10) {
                Text(item.note).lineSpacing(3)
                Divider()
                Text(item.url.path.replacingOccurrences(of:NSHomeDirectory(),with:"~")).font(.caption).foregroundStyle(Color.mist).fixedSize(horizontal:false,vertical:true)
                Button("在访达中显示") { NSWorkspace.shared.activateFileViewerSelecting([item.url]) }.buttonStyle(.link)
            }.padding(16).modifier(Frost())
            Text("只移动这个目录，不参与每周自动清理。").font(.caption).foregroundStyle(Color.mist)
            Spacer()
            primary("将此目录移入废纸篓",icon:"trash") { model.start(reviewed:item); navigate(.home) }.disabled(model.busy)
            Button("保留并返回") { navigate(.home) }.buttonStyle(.plain)
        }
    }
    var settings: some View {
        VStack(alignment:.leading,spacing:16) {
            VStack(alignment:.leading,spacing:13) {
                HStack {
                Text("缓存保留时间").fontWeight(.medium)
                Spacer()
                Picker("保留时间",selection:Binding(get:{model.period},set:model.setPeriod)) {
                    ForEach([7,14,30],id:\.self) { i in Text("\(i) 天").tag(i) }
                }.labelsHidden().pickerStyle(.segmented)
                }
                Divider()
                HStack { Text("流光跑马灯"); Spacer(); Toggle("流光跑马灯",isOn:Binding(get:{model.lights},set:model.setLights)).labelsHidden() }
                HStack { Text("登录时启动"); Spacer(); Toggle("登录时启动",isOn:Binding(get:{model.login},set:model.changeLogin)).labelsHidden() }
                if !model.loginHint.isEmpty {
                    Button(model.loginHint) { SMAppService.openSystemSettingsLoginItems() }.buttonStyle(.link)
                }
            }.toggleStyle(.switch).controlSize(.small).padding(16).modifier(Frost()).disabled(model.busy)
            VStack(alignment:.leading,spacing:9) {
                Text(model.auto ? "每周自动清理已开启" : "每周自动清理已关闭").fontWeight(.semibold)
                if model.auto, let date = model.next { Text("下次 " + date.formatted(date:.abbreviated,time:.shortened)) }
                Text("自动清理沿用首页勾选的类别和保留时间。若到期时程序未运行，下次启动后补做。运行中的应用会跳过。")
                    .foregroundStyle(Color.mist).font(.system(size:12)).lineSpacing(3)
                if !model.summary.isEmpty { Text(model.summary).font(.caption) }
            }.padding(.horizontal,4)
            VStack(alignment:.leading,spacing:7) {
                Label("保护个人文件",systemImage:"checkmark.shield").foregroundStyle(Color.ice)
                Text("不扫描文稿、下载文件夹或音乐工程。日常缓存移入废纸篓的「澄空」文件夹。Xcode 目录只能单独确认。")
                    .font(.system(size:12)).lineSpacing(3).foregroundStyle(Color.mist)
            }.frame(maxWidth:.infinity,alignment:.leading).padding(14).modifier(Frost())
            Spacer(minLength:0)
            HStack {
                Text("澄空  1.1").font(.caption).foregroundStyle(Color.mist)
                Spacer()
                Button { NSApp.terminate(nil) } label: { Text("退出澄空").padding(.horizontal,12).padding(.vertical,4) }.buttonStyle(LiquidButton()).disabled(model.busy)
            }
        }.padding(.top,20)
    }
    func details(_ s: Source) -> some View {
        let items = model.report.batches.filter { $0.source == s }.flatMap(\.entries).sorted { $0.bytes > $1.bytes }
        return VStack(alignment:.leading,spacing:12) {
            if model.report.blocked.contains(s) { Text("应用运行中，退出后重新扫描才能清理。").foregroundStyle(Color.ice) }
            Text("\(items.count) 个文件 · 按大小排序 · 点击在访达中显示").foregroundStyle(Color.mist).font(.caption)
            if items.isEmpty {
                Spacer()
                ContentUnavailableView(model.report.blocked.contains(s) ? "退出应用后重新扫描" : "没有符合条件的缓存",systemImage:s.icon)
                Spacer()
            } else {
                ScrollView {
                    LazyVStack(spacing:0) {
                        ForEach(items,id:\.path) { file in
                            Button {
                                let url = FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent(file.path)
                                NSWorkspace.shared.activateFileViewerSelecting([url])
                            } label:{
                                VStack(alignment:.leading,spacing:4) {
                                    HStack {
                                        Text((file.path as NSString).lastPathComponent).lineLimit(1).truncationMode(.middle)
                                        Spacer()
                                        Text(sizeText(file.bytes)).foregroundStyle(Color.ice).fixedSize()
                                    }
                                    Text((file.path as NSString).deletingLastPathComponent).font(.caption).lineLimit(1).truncationMode(.middle).foregroundStyle(Color.mist)
                                }.padding(12).contentShape(Rectangle())
                            }.buttonStyle(.plain).help(file.path)
                            Divider()
                        }
                    }
                }.modifier(Frost())
            }
        }.padding(.top,14)
    }
    func review(weekly:Bool) -> some View {
        VStack(spacing:12) {
            Spacer()
            Image(systemName:weekly ? "calendar.badge.clock" : "trash")
                .font(.system(size:34,weight:.light)).foregroundStyle(Color.ice)
            Text(weekly ? "每 7 天自动移入废纸篓" : "移入废纸篓 " + sizeText(model.total)).font(.title2.bold())
            VStack(spacing:7) {
                ForEach(Source.allCases.filter { model.enabled.contains($0) }) { s in
                    let items = model.report.chosen([s])
                    HStack {
                        Text(s.rawValue)
                        Spacer()
                        Text(weekly ? s.label : (model.report.blocked.contains(s) ? "已跳过" : sizeText(items.reduce(0) { $0 + $1.bytes }))).foregroundStyle(Color.mist)
                    }
                }
            }.padding(16).modifier(Frost())
            Text(weekly ? "首次在 7 天后执行。之后按首页选择，自动处理至少 \(model.period) 天未使用的缓存，不再逐次询问。运行中的应用会被跳过。" : "只移动本次预览中仍符合条件的缓存。文件按原目录保存在废纸篓的「澄空」文件夹中。")
                .foregroundStyle(Color.mist).lineSpacing(3).fixedSize(horizontal:false,vertical:true)
            Text("清空废纸篓后才会释放磁盘空间。").font(.caption).foregroundStyle(Color.ice)
            Spacer()
            primary(weekly ? "开启每周自动清理" : "移入废纸篓",icon:weekly ? "calendar" : "trash") {
                if weekly {model.schedule(true)} else {model.start(manual:true)}
                navigate(.home)
            }
            Button("取消") { navigate(.home) }.buttonStyle(.plain)
        }
    }
    var body: some View {
        VStack(spacing:4) {
            header
            Group {
                switch model.page {
                case .home: home
                case .settings: settings
                case .details(let s): details(s)
                case .confirm: review(weekly:false)
                case .schedule: review(weekly:true)
                case .inspect(let item): inspect(item)
                }
            }.frame(maxWidth:.infinity,maxHeight:.infinity,alignment:.top)
        }
        .padding(20).frame(width:390,height:608)
        .background {
            ZStack {
                LinearGradient(colors:[Color(red:0.075,green:0.135,blue:0.22),Color.deep,Color(red:0.08,green:0.105,blue:0.18)],startPoint:.topLeading,endPoint:.bottomTrailing)
                RadialGradient(colors:[Color.sky.opacity(0.28),.clear],center:UnitPoint(x:0.77,y:0.23),startRadius:5,endRadius:205)
                RadialGradient(colors:[Color.iris.opacity(0.23),.clear],center:UnitPoint(x:0.1,y:0.91),startRadius:0,endRadius:180)
            }.ignoresSafeArea()
        }.foregroundStyle(.white).environment(\.colorScheme,.dark)
    }
}
