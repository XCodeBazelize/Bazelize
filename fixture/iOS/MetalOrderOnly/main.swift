import Foundation

// MARK: - Entry point

/// Built after the metal library without carrying it.
let url = Bundle.main.url(forResource: "SceneShaders", withExtension: "metallib")
print(url == nil ? "absent" : "present")
