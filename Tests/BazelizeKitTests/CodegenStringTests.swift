import PathKit
import Testing
@testable import BazelizeKit

/// The small string and path rules codegen leans on.
struct CodegenStringTests {
    // MARK: importedModuleNames

    @Test(arguments: [
        ("@import Accelerate;", ["Accelerate"]),
        ("@import   UIKit ;", ["UIKit"]),
        ("@import Foo.Bar;", ["Foo"]),
        ("#import <Foundation/Foundation.h>", ["Foundation"]),
        ("#include <CoreFoundation/CoreFoundation.h>", ["CoreFoundation"]),
        ("#  import <Metal/Metal.h>", ["Metal"]),
        ("#" + "\t" + "import <UIKit/UIKit.h>", ["UIKit"]),
        ("@import _Private;", ["_Private"]),
    ])
    func aFrameworkImportNamesItsModule(source: String, modules: [String]) {
        #expect(source.importedModuleNames == modules)
    }

    @Test(arguments: [
        "",
        #"#import "Local.h""#,
        #"#include "Local.h""#,
        "#import <vector>",
        "#include <stdio.h>",
        "import Foundation",
        "@property import",
        "#importxx <A/A.h>",
        "@import ;",
        "@import 9Lives;",
    ])
    func whatIsNotAFrameworkImportNamesNothing(source: String) {
        #expect(source.importedModuleNames.isEmpty)
    }

    @Test
    func everyImportInAFileIsFoundWhateverItsSpelling() {
        let source = """
        #import "Local.h"
        #import <Foundation/Foundation.h>
        @import Accelerate;
        #include <CoreFoundation/CoreFoundation.h>
        @import Metal;
        """

        #expect(Set(source.importedModuleNames) == ["Foundation", "Accelerate", "CoreFoundation", "Metal"])
    }

    // MARK: copyFilesRuleName

    @Test(arguments: [
        ("Scripts", "Scripts"),
        ("Resources/Scripts", "Resources_Scripts"),
        ("a/b/c", "a_b_c"),
        ("", ""),
    ])
    func aDirectoryNamesItsCopyRuleAfterTheRootAndItsPath(directory: String, suffix: String) {
        #expect(directory.copyFilesRuleName == "\(Target.copyFilesRoot)_\(suffix)")
    }

    // MARK: droppingSourcesPrefix

    @Test(arguments: [
        ("Sources/A.png", "A.png"),
        ("Sources/Assets.xcassets/Icon.png", "Assets.xcassets/Icon.png"),
        ("Sources/", ""),
        ("A.png", "A.png"),
        ("Sources", "Sources"),
        ("SourcesExtra/A.png", "SourcesExtra/A.png"),
        ("Resources/Sources/A.png", "Resources/Sources/A.png"),
        ("sources/A.png", "sources/A.png"),
    ])
    func onlyALeadingSourcesDirectoryIsDropped(path: String, expected: String) {
        #expect(path.droppingSourcesPrefix == expected)
    }

    // MARK: isHeader

    @Test(arguments: ["a.h", "a.hh", "a.hpp", "a.hxx", "dir/a.h", "a.H", "a.HPP", "A.Hxx", "a.b.h", "/abs/a.h"])
    func aHeaderExtensionMakesAHeaderWhateverItsCase(path: String) {
        #expect(Path(path).isHeader)
    }

    @Test(arguments: ["a.m", "a.swift", "a.c", "a.cpp", "a.hs", "a.hpp.bak", "h", "a", "dir.h/a", ".h"])
    func anythingElseIsNotAHeader(path: String) {
        #expect(!Path(path).isHeader)
    }
}
