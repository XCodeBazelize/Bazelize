import Testing
@testable import BazelizeKit

/// Autolinking reads the frameworks an SDK ships; an SDK that cannot be read
/// stops generation rather than generating as if it shipped none.
struct SDKFrameworksTests {
    @Test
    func anSDKXcrunCannotFindStopsTheRunNamingIt() async throws {
        let sdk = "bazelize-no-such-sdk"

        let error = await #expect(throws: SDKLookupError.self) {
            try await SDKFrameworks.frameworks(of: sdk)
        }

        #expect(error?.sdk == sdk)
        #expect(error?.description.contains("--sdk \(sdk) --show-sdk-path") == true)
        #expect(error?.description.contains("cannot be located") == true)
    }

    @Test
    func anInstalledSDKListsItsFrameworks() async throws {
        let frameworks = try await SDKFrameworks.frameworks(of: "macosx")

        #expect(frameworks.contains("Foundation"))
        #expect(frameworks.contains("UIKit"))
    }
}
