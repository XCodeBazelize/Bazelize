BAZELIZE = ../../.build/debug/bazelize
TUIST = tuist
OUTPUT = App

# What `bazel test` runs: the macOS unit test, on the host. The iOS test bundles
# need a Simulator to run, which CI does not use, so they are only built.
MAC_TESTS = //Targets/MacBundleTests
IOS_TESTS = \
	//Targets/ExampleTests \
	//Targets/Framework1Tests \
	//Targets/Framework2Tests \
	//Targets/Framework3Tests

.PHONY: project
project:
	@$(TUIST) generate --no-open

.PHONY: bazelize
bazelize: project
	@$(BAZELIZE) --input Example.xcodeproj --output $(OUTPUT)

.PHONY: build
build: bazelize
	cd $(OUTPUT) && bazel build //Targets/Example

.PHONY: run
run: bazelize
	cd $(OUTPUT) && bazel run --config=Debug //Targets/Example

.PHONY: releaseRun
releaseRun: bazelize
	cd $(OUTPUT) && bazel run --config=Release //Targets/Example

.PHONY: test
test:
	cd $(OUTPUT) && bazel test $(MAC_TESTS)

.PHONY: build-tests
build-tests:
	cd $(OUTPUT) && bazel build $(IOS_TESTS)

.PHONY: clear
clear:
	-rm -rf $(OUTPUT)
