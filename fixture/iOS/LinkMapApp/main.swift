/// The symbol CI looks for in this app's link map. A C name is spelled the same
/// in the map as here; a Swift one is mangled.
@_cdecl("bazelize_linkmap_probe")
@inline(never)
func linkMapProbe() -> Int32 {
    42
}

print(linkMapProbe())
