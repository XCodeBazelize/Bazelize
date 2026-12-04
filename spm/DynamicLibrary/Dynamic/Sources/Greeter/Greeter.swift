import MachO.dyld

public enum Greeter {
    public static func greeting(for name: String) -> String {
        "Hello, \(name)"
    }

    /// Whether this module was loaded as `libGreeterKit.dylib`: true when it
    /// was linked as a dynamic library, false when it was compiled into its
    /// consumer.
    public static var isLoadedDynamically: Bool {
        (0..<_dyld_image_count()).contains { index in
            guard let name = _dyld_get_image_name(index) else { return false }
            return String(cString: name).hasSuffix("/libGreeterKit.dylib")
        }
    }
}
