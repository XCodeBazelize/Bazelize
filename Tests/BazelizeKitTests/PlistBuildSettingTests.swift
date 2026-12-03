import Testing
import Xcode
@testable import BazelizeKit

/// What an `Info.plist` value becomes when its `$(SETTING)` references are
/// expanded from the target's build settings, and which versions survive.
struct PlistBuildSettingTests {
    private let settings = BuildSettings(
        name: "Debug",
        setting: ["FOO": "one", "BAR": "two", "PRODUCT_NAME": "App"])

    @Test(arguments: [
        ("$(FOO)", "one"),
        ("${FOO}", "one"),
        ("a$(FOO)b${BAR}c", "aonebtwoc"),
        ("$(FOO)$(FOO)", "oneone"),
        ("plain", "plain"),
        ("", ""),
    ])
    func aReferenceIsReplacedByItsSetting(value: String, expanded: String) {
        #expect(value.resolvingBuildSettingReferences(with: settings) == expanded)
    }

    @Test(arguments: [
        "$(MISSING)",
        "${MISSING}",
        "$(MISSING:lower)",
        "$(MISSING:rfc1034identifier)",
        "$FOO",
    ])
    func aReferenceNothingDefinesIsLeftAsItWas(value: String) {
        #expect(value.resolvingBuildSettingReferences(with: settings) == value)
    }

    @Test
    func aDefaultModifierAnswersWhatAMissingSettingIs() {
        #expect("$(MISSING:default=fallback)".resolvingBuildSettingReferences(with: settings) == "fallback")
        #expect("$(MISSING:default=)".resolvingBuildSettingReferences(with: settings) == "")
        #expect("$(FOO:default=fallback)".resolvingBuildSettingReferences(with: settings) == "one")
    }

    @Test
    func aVariablePlisttoolSubstitutesItselfIsNotTouched() {
        #expect("$(PRODUCT_NAME)".resolvingBuildSettingReferences(with: settings) == "$(PRODUCT_NAME)")
        #expect(
            "$(PRODUCT_NAME)".resolvingBuildSettingReferences(with: settings, reserved: []) == "App")
    }

    @Test
    func aReferenceLeftOverIsReportedUnlessPlisttoolTakesIt() {
        #expect("$(FOO)".hasUnresolvedBuildSettingReference())
        #expect("${FOO}".hasUnresolvedBuildSettingReference())
        #expect("x $(PRODUCT_NAME) $(FOO)".hasUnresolvedBuildSettingReference())
        #expect(!"$(PRODUCT_NAME)".hasUnresolvedBuildSettingReference())
        #expect(!"no references".hasUnresolvedBuildSettingReference())
        #expect(!"$(FOO)".hasUnresolvedBuildSettingReference(reserved: Set(["FOO"])))
    }

    @Test(arguments: ["1", "1.0", "1.2.3", "1.2.3.4", "10.20.30.40", "1.0b2", "1.0b123", "1.0beta1"])
    func aBundleVersionRulesAppleAccepts(value: String) {
        #expect(!Target.isInvalidVersion(key: .bundleVersion, value: value))
    }

    @Test(arguments: ["", "UNDEFINED", "1.2.3.4.5", "1.0b1234", "v1.0", "1.", ".1", "1..0", "1.0 "])
    func aBundleVersionRulesAppleRejects(value: String) {
        #expect(Target.isInvalidVersion(key: .bundleVersion, value: value))
    }

    @Test
    func aShortVersionStringTakesNoSuffix() {
        #expect(!Target.isInvalidVersion(key: .bundleShortVersionString, value: "1.2.3"))
        #expect(Target.isInvalidVersion(key: .bundleShortVersionString, value: "1.0b2"))
        #expect(Target.isInvalidVersion(key: .bundleShortVersionString, value: "1.2.3.4.5"))
    }

    @Test
    func aValueStillToBeExpandedOrOfAnUncheckedKeyIsNotCalledInvalid() {
        #expect(!Target.isInvalidVersion(key: .bundleVersion, value: "$(CURRENT_PROJECT_VERSION)"))
        #expect(!Target.isInvalidVersion(key: .bundleName, value: "not a version"))
        #expect(!Target.isInvalidVersion(key: nil, value: "not a version"))
    }

    @Test
    func aBuildSettingVersionIsUsedOnlyWhenItIsAVersion() {
        #expect(Target.version("1.2", key: .bundleShortVersionString) == "1.2")
        #expect(Target.version("42", key: .bundleVersion) == "42")
        #expect(Target.version(nil, key: .bundleVersion) == nil)
        #expect(Target.version("", key: .bundleVersion) == nil)
        #expect(Target.version("UNDEFINED", key: .bundleVersion) == nil)
        #expect(Target.version("$(CURRENT_PROJECT_VERSION)", key: .bundleVersion) == nil)
        #expect(Target.version("${CURRENT_PROJECT_VERSION}", key: .bundleVersion) == nil)
        #expect(Target.version("1.0b2", key: .bundleShortVersionString) == nil)
    }

    @Test
    func aKeyWithNoVersionPatternKeepsAnyValueWithoutAReference() {
        #expect(Target.version("Anything", key: .bundleName) == "Anything")
        #expect(Target.version("a$b", key: .bundleName) == nil)
    }
}
