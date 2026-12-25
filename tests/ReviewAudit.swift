import Foundation
@main enum Inspect {
    static func main() {
        let start = Date()
        for x in Engine(days:7).reviewItems() { print(x.name,x.bytes,x.snapshot.count) }
        print(Date().timeIntervalSince(start))
    }
}
