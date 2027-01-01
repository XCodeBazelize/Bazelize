import Foundation
import PathKit

extension Bazel {
    /// tools/maccatalyst.bzl
    ///
    /// Bazel has no Mac Catalyst platform. apple_support defines the constraint
    /// value and no toolchain for it, rules_swift has no triple for it, and
    /// rules_apple no rule that bundles it (bazelbuild/rules_apple#658). What
    /// exists is the macOS toolchain, and Catalyst is the macOS SDK, its
    /// `iOSSupport` frameworks, and the `macabi` triple. So a Catalyst build is
    /// the macOS configuration with those added, and it is switched by a
    /// transition on the rule that asks for it: nothing else in the workspace is
    /// built differently, and no `--config` has to be remembered.
    struct MacCatalystTransition: BazelFile {
        // MARK: Lifecycle

        init(_ root: Path) {
            path = root + "tools" + "maccatalyst.bzl"
        }

        // MARK: Internal

        /// The flag a build sets to say it is a Catalyst one. Conditions in
        /// generated rules select on it: a Catalyst build is a macOS build for
        /// Bazel, so the OS constraint alone cannot tell the two apart.
        static let flag = "//tools:catalyst"
        static let flagOn = "//tools:catalyst_on"
        static let flagOff = "//tools:catalyst_off"

        let path: Path

        let code = #"""
        """Mac Catalyst as a configuration of the macOS toolchain."""

        _SUPPORT = "__BAZEL_XCODE_SDKROOT__/System/iOSSupport/System/Library"
        _SWIFT_COPT = "@build_bazel_rules_swift//swift:copt"

        def _transition_impl(settings, attr):
            arch = "arm64" if "arm64" in settings["//command_line_option:cpu"] else "x86_64"
            triple = "{}-apple-ios{}-macabi".format(arch, attr.ios_version)
            frameworks = _SUPPORT + "/Frameworks"
            return {
                "//command_line_option:copt": settings["//command_line_option:copt"] + [
                    "-target",
                    triple,
                    "-iframework",
                    frameworks,
                ],
                # The toolchain writes its own `-target` after everything a user
                # passes to a link, and clang takes the last one. Without this
                # the macOS triple wins and the link is a macOS one.
                "//command_line_option:features": settings["//command_line_option:features"] + [
                    "-default_required_flags",
                ],
                "//command_line_option:linkopt": settings["//command_line_option:linkopt"] + [
                    "-target",
                    triple,
                    "-F",
                    frameworks,
                    "-F",
                    _SUPPORT + "/PrivateFrameworks",
                ],
                _SWIFT_COPT: settings[_SWIFT_COPT] + [
                    "-target",
                    triple,
                    "-F",
                    frameworks,
                ],
                "//tools:catalyst": True,
            }

        maccatalyst_transition = transition(
            implementation = _transition_impl,
            inputs = [
                "//command_line_option:copt",
                "//command_line_option:cpu",
                "//command_line_option:features",
                "//command_line_option:linkopt",
                _SWIFT_COPT,
            ],
            outputs = [
                "//command_line_option:copt",
                "//command_line_option:features",
                "//command_line_option:linkopt",
                _SWIFT_COPT,
                "//tools:catalyst",
            ],
        )

        """#
    }

    /// tools/maccatalyst_unit_test.bzl
    ///
    /// The macOS `xctest` refuses a bundle built for Catalyst. Xcode runs it
    /// with `DYLD_FORCE_PLATFORM=6`, which makes the process one of Catalyst's.
    struct MacCatalystUnitTest: BazelFile {
        // MARK: Lifecycle

        init(_ root: Path) {
            path = root + "tools" + "maccatalyst_unit_test.bzl"
        }

        // MARK: Internal

        let path: Path

        let code = #"""
        """Runs the Mac Catalyst build of a macOS test bundle."""

        load("//tools:maccatalyst.bzl", "maccatalyst_transition")

        _RUNNER = r'''#!/bin/bash
        set -euo pipefail

        developer=${DEVELOPER_DIR:-$(xcode-select -p)}
        platform="$developer/Platforms/MacOSX.platform/Developer"
        work=$(mktemp -d "${TEST_TMPDIR:-${TMPDIR:-/tmp}}/maccatalyst.XXXXXX")
        trap 'rm -rf "$work"' EXIT

        unzip -q "%(test_bundle_path)s" -d "$work"
        bundle=$(find "$work" -maxdepth 1 -name '*.xctest' -print -quit)
        [ -n "$bundle" ] || { echo "the archive holds no .xctest bundle" >&2; exit 1; }

        # Only xctest is a Catalyst process: the variable is not exported.
        log="$work/xctest.log"
        set +e
        DYLD_FORCE_PLATFORM=6 \
            DYLD_FRAMEWORK_PATH="$platform/Library/Frameworks" \
            DYLD_LIBRARY_PATH="$platform/usr/lib" \
            "$platform/Library/Xcode/Agents/xctest" "$bundle" 2>&1 | tee "$log"
        status=${PIPESTATUS[0]}
        set -e

        [ "$status" -eq 0 ] || exit "$status"
        # xctest succeeds for a bundle that holds no test.
        grep -Eq 'Executed [1-9][0-9]* tests?|Test run with [1-9][0-9]* tests?' "$log" || {
            echo "xctest succeeded without executing a test" >&2
            exit 1
        }
        '''

        def _maccatalyst_unit_test_impl(ctx):
            executable = ctx.actions.declare_file(ctx.label.name + ".sh")
            ctx.actions.write(
                executable,
                _RUNNER.replace("%(test_bundle_path)s", ctx.file.bundle.short_path),
                is_executable = True,
            )
            xcode_config = ctx.attr._xcode_config[apple_common.XcodeVersionConfig]

            return [
                DefaultInfo(
                    executable = executable,
                    runfiles = ctx.runfiles(files = [ctx.file.bundle]),
                ),
                RunEnvironmentInfo(environment = apple_common.apple_host_system_env(xcode_config)),
                testing.ExecutionInfo({"requires-darwin": ""}),
            ]

        maccatalyst_unit_test = rule(
            implementation = _maccatalyst_unit_test_impl,
            attrs = {
                "bundle": attr.label(
                    allow_single_file = [".zip"],
                    cfg = maccatalyst_transition,
                    mandatory = True,
                ),
                "ios_version": attr.string(mandatory = True),
                "_xcode_config": attr.label(
                    default = configuration_field(
                        fragment = "apple",
                        name = "xcode_config_label",
                    ),
                ),
            },
            fragments = ["apple"],
            test = True,
        )

        """#
    }

    /// tools/maccatalyst_application.bzl
    ///
    /// `macos_application`, built the way Catalyst builds an iOS application.
    struct MacCatalystApplication: BazelFile {
        // MARK: Lifecycle

        init(_ root: Path) {
            path = root + "tools" + "maccatalyst_application.bzl"
        }

        // MARK: Internal

        let path: Path

        let code = #"""
        """The Mac Catalyst build of an application."""

        load("//tools:maccatalyst.bzl", "maccatalyst_transition")

        def _maccatalyst_application_impl(ctx):
            # A target reached through a transition is a one element list.
            app = ctx.attr.app[0]
            providers = [DefaultInfo(files = app[DefaultInfo].files)]

            # The application's link map, which `--output_groups=linkmaps` asks
            # this target for.
            if OutputGroupInfo in app and hasattr(app[OutputGroupInfo], "linkmaps"):
                providers.append(OutputGroupInfo(linkmaps = app[OutputGroupInfo].linkmaps))
            return providers

        maccatalyst_application = rule(
            implementation = _maccatalyst_application_impl,
            attrs = {
                "app": attr.label(
                    cfg = maccatalyst_transition,
                    mandatory = True,
                ),
                "ios_version": attr.string(mandatory = True),
            },
        )

        """#
    }
}
