import Testing
@testable import BazelizeKit

/// A definition either survives as a `-D` flag, or has to be force-included as a
/// header: Bazel re-tokenizes `defines` and the swift worker mangles quoting.
struct PreprocessorDefinitionTests {
    @Test(arguments: [
        "NAME",
        "_name",
        "NAME_2",
        "NAME=",
        "NAME=1",
        "NAME=value",
        "NAME=a.b/c+d-e_f",
        "NAME=./path/to",
    ])
    func aDefinitionNoShellRewritesStaysAFlag(definition: String) {
        #expect(Target.isPlainDefine(definition))
    }

    @Test(arguments: [
        "",
        "1NAME",
        #"NAME="quoted""#,
        #"ID=@"com.example""#,
        "NAME='single'",
        "NAME=two words",
        "NAME=$(OTHER)",
        "NAME=a;b",
        "NAME(x)=x",
        "NAME =1",
        "-DNAME",
        "NAME" + "\n",
    ])
    func aDefinitionAShellWouldRewriteMovesToTheHeader(definition: String) {
        #expect(!Target.isPlainDefine(definition))
    }
}
