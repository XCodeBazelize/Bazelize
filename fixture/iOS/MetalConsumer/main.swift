import Foundation
import Metal

// MARK: - Entry point

/// Loads the metal library from this app's own bundle and lists its functions.
guard let url = Bundle.main.url(forResource: "SceneShaders", withExtension: "metallib") else {
    print("SceneShaders.metallib is not in the bundle")
    exit(1)
}

guard let device = MTLCreateSystemDefaultDevice() else {
    print("no Metal device")
    exit(2)
}

let library = try device.makeLibrary(URL: url)
print(library.functionNames.sorted().joined(separator: ","))
