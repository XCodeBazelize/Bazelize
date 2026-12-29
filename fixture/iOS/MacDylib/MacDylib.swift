// MARK: - MacDylib

public enum MacDylib {
    public static let answer = 42
}

@_cdecl("bazelize_dylib_marker")
public func dylibMarker() -> Int { MacDylib.answer }
