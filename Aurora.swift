import SwiftUI

extension Color {
    static let ice = Color(red:0.45, green:0.96, blue:0.96)
    static let sky = Color(red:0.33, green:0.68, blue:1)
    static let iris = Color(red:0.61, green:0.54, blue:1)
    static let mist = Color(red:0.70, green:0.77, blue:0.86)
    static let deep = Color(red:0.045, green:0.075, blue:0.135)
}

struct Aurora: View {
    var moving: Bool
    var fast: Bool
    var body: some View {
        TimelineView(.animation(minimumInterval:1.0/24,paused:!moving)) { tick in
            let seconds = moving ? tick.date.timeIntervalSinceReferenceDate : 0
            let travel = seconds.truncatingRemainder(dividingBy:fast ? 1.5 : 9) / (fast ? 1.5 : 9)
            let phase = travel * 2 * .pi
            Canvas { canvas,size in
                let d = min(size.width,size.height), center = CGPoint(x:size.width/2,y:size.height/2)
                canvas.translateBy(x:center.x,y:center.y)
                canvas.scaleBy(x:d/144,y:d/144)
                let gradient = Gradient(colors:[.ice,.sky,.iris,.sky,.ice])
                let circle = Path(ellipseIn:CGRect(x:-48,y:-48,width:96,height:96))
                canvas.fill(circle,with:.radialGradient(Gradient(colors:[.white.opacity(0.10),.sky.opacity(0.10),.sky.opacity(0.3),.ice.opacity(0.45)]),center:CGPoint(x:-11,y:-10),startRadius:4,endRadius:67))
                canvas.stroke(circle,with:.linearGradient(Gradient(colors:[.white.opacity(0.8),.ice.opacity(0.10),.iris.opacity(0.7)]),startPoint:CGPoint(x:-40,y:-40),endPoint:CGPoint(x:36,y:40)),lineWidth:0.8)
                canvas.blendMode = .plusLighter
                for i in 0..<33 {
                    let v = Double(i)/32
                    var path = Path()
                    for sample in 0...112 {
                        let a = Double(sample) * .pi / 56
                        let r = 41 + 8 * cos(3*a+v*3.6+phase) + 6*sin(2*a-v*2.7-phase)
                        let x = r*cos(a) * (1+0.09*cos(v*3.14))
                        let y = r*sin(a) + 10 * cos(a*2 + v*3.2 - phase)
                        if sample == 0 {path.move(to:CGPoint(x:x,y:y))}
                        else {path.addLine(to:CGPoint(x:x,y:y))}
                    }
                    canvas.stroke(path,with:.linearGradient(gradient,startPoint:CGPoint(x:-52,y:-32),endPoint:CGPoint(x:53,y:38)),lineWidth:i % 8 == 0 ? 0.86 : 0.42)
                }
                for i in 0..<72 {
                    let a = Double(i) * .pi / 36
                    let intensity = pow((cos(a-phase)+1)*0.5,9)
                    let r = 61.0
                    let length = (i % 6 == 0 ? 3.6 : 1.3) + intensity*2.8
                    var p = Path()
                    p.move(to:CGPoint(x:cos(a)*r,y:sin(a)*r))
                    p.addLine(to:CGPoint(x:cos(a)*(r+length),y:sin(a)*(r+length)))
                    canvas.stroke(p,with:.color(Color.ice.opacity(0.21+0.79*intensity)),style:StrokeStyle(lineWidth:1.2,lineCap:.round))
                }
                let point = CGPoint(x:61*cos(phase),y:61*sin(phase))
                canvas.fill(Path(ellipseIn:CGRect(x:point.x-11,y:point.y-11,width:22,height:22)),with:.radialGradient(Gradient(colors:[.ice,.ice.opacity(0)]),center:point,startRadius:0,endRadius:11))
            }
            .overlay { Image(systemName:"sparkles").font(.system(size:24,weight:.medium)).foregroundStyle(.white).shadow(color:.ice,radius:6) }
        }.accessibilityHidden(true)
    }
}

struct Frost: ViewModifier {
    func body(content: Content) -> some View {
        content.background(.white.opacity(0.055),in:.rect(cornerRadius:19))
            .overlay { RoundedRectangle(cornerRadius:19).strokeBorder(.white.opacity(0.105),lineWidth:0.75).allowsHitTesting(false) }
    }
}

struct LiquidButton: ButtonStyle {
    var prominent = false
    func makeBody(configuration: Configuration) -> some View {
        Lens(prominent:prominent, pressed:configuration.isPressed) {
            configuration.label
        }
    }
}

// Glass supplies the live material. Two narrow reflections track the cursor over it.
struct Lens<Content:View>: View {
    let prominent: Bool
    let pressed: Bool
    @ViewBuilder let content: Content
    private final class Cursor:ObservableObject {
        @Published var hover = false
        @Published var x: CGFloat = 0.21
        var width:CGFloat = 1
    }
    @StateObject private var cursor = Cursor()
    private var x:CGFloat { cursor.x }
    private var hover:Bool { cursor.hover }
    @Environment(\.isEnabled) var enabled
    @Environment(\.accessibilityReduceMotion) var still
    @Environment(\.accessibilityReduceTransparency) var opaque
    private var fill: LinearGradient {
        let tint = [Color(red:0.12,green:0.78,blue:1.0),Color(red:0.06,green:0.42,blue:0.96),Color(red:0.20,green:0.48,blue:1)]
        let neutral = [Color.white.opacity(0.18),.white.opacity(0.035),.white.opacity(0.10)]
        return LinearGradient(colors:prominent ? tint : neutral,startPoint:.topLeading,endPoint:.bottomTrailing)
    }
    var body:some View {
        content
            .foregroundStyle(.white)
            .shadow(color:.black.opacity(0.26),radius:1,y:1)
            .padding(prominent ? 7 : 4)
            .background {
                ZStack {
                    Capsule().fill(fill).opacity(opaque ? 1 : (prominent ? 0.76 : 0.92))
                        .glassEffect(.clear.interactive(),in:.capsule)
                    Capsule().fill(LinearGradient(stops:[
                        .init(color:.white.opacity(0.32),location:0),
                        .init(color:.white.opacity(0.06),location:0.2),
                        .init(color:.clear,location:0.42),
                        .init(color:.black.opacity(0.09),location:0.73),
                        .init(color:Color.ice.opacity(0.22),location:1)
                    ],startPoint:.top,endPoint:.bottom))
                    Capsule().fill(RadialGradient(colors:[.white.opacity(hover ? 0.35 : 0.17),.clear],center:UnitPoint(x:x,y:-0.2),startRadius:0,endRadius:prominent ? 96 : 35))
                    Capsule().strokeBorder(.white.opacity(0.23),lineWidth:0.65)
                    Capsule().strokeBorder(RadialGradient(colors:[.white,.clear],center:UnitPoint(x:x,y:0),startRadius:1,endRadius:prominent ? 86 : 26),lineWidth:1.25)
                    Capsule().strokeBorder(RadialGradient(colors:[.white.opacity(0.8),.clear],center:UnitPoint(x:1-x,y:1),startRadius:1,endRadius:prominent ? 65 : 20),lineWidth:1)
                    if prominent {
                        Capsule().fill(RadialGradient(colors:[Color.ice.opacity(0.48),.clear],center:UnitPoint(x:1-x,y:1.54),startRadius:0,endRadius:54))
                        Capsule().fill(LinearGradient(stops:[
                            .init(color:.white.opacity(0.08),location:0),
                            .init(color:.white.opacity(0.2),location:0.06),
                            .init(color:.white.opacity(0),location:0.23)
                        ],startPoint:.top,endPoint:.bottom)).padding(2)
                    }
                }.clipShape(.capsule).shadow(color:prominent ? .sky.opacity(hover ? 0.45 : 0.26) : .black.opacity(0.22),radius:prominent ? 11 : 4,y:4)
            }
            .contentShape(.capsule)
            .onGeometryChange(for:CGFloat.self) { $0.size.width } action: { cursor.width = $0 }
            .onContinuousHover { phase in
                guard enabled && !still else { return }
                switch phase {
                case .active(let point):
                    if !hover { cursor.hover = true }
                    cursor.x = min(0.96,max(0.04,point.x / max(cursor.width,1)))
                case .ended: cursor.hover = false; cursor.x = 0.21
                }
            }
            .scaleEffect(still ? 1 : pressed ? 0.956 : hover ? 1.019 : 1)
            .brightness(pressed ? -0.07 : hover ? 0.06 : 0)
            .opacity(enabled ? 1 : 0.46)
            .animation(still ? nil : .spring(response:0.26,dampingFraction:0.75),value:pressed)
            .animation(still ? nil : .easeOut(duration:0.16),value:hover)
    }
}
