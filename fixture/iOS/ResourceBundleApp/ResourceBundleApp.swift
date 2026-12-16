import Foundation
import ProbeCompanion
import ProbeSupport

@main
struct ResourceBundleApp {
    static func main() throws {
        guard try Support.text() == "support", try Companion.text() == "companion" else {
            fatalError("application resource bundles differ from SwiftPM")
        }
        print("application resources ok")
    }
}
