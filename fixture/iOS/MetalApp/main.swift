import Foundation
import Metal

// MARK: - Entry point

/// Loads the app's own `default.metallib` and lists its functions.
guard let device = MTLCreateSystemDefaultDevice() else {
    print("no Metal device")
    exit(2)
}

let library = try device.makeDefaultLibrary(bundle: .main)
print(library.functionNames.sorted().joined(separator: ","))
