import Foundation
@main enum Audit {
    static func main() {
        for days in [7,14,30] {
            let start = Date()
            let report = Engine(days:days).scan()
            print(days,Date().timeIntervalSince(start),report.unavailable)
            for s in Source.allCases {
                let list = report.chosen([s])
                print(s.rawValue, list.count, list.reduce(0) {$0 + $1.bytes})
            }
        }
    }
}
