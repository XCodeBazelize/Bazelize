.PHONY: install
install: release
	@sudo cp .build/release/bazelize /usr/local/bin

.PHONY: release
release:
	swift build -c release

.PHONY: coherent
coherent:
	coherent-swift report

.PHONY: format
format:
	python3 scripts/format-swift.py

.PHONY: build
build:
	swift build

.PHONY: test
test:
	swift test

# The snapshot tests read fixture/iOS/Example.xcodeproj, which Tuist generates and
# Git ignores. These are the two commands CI runs; repeat them after Project.swift
# changes.
.PHONY: fixture
fixture:
	tuist generate --path fixture/iOS --no-open
	python3 .github/scripts/prepare-xcode-fixture.py

.PHONY: install-hooks
install-hooks:
	git config --local core.hooksPath .githooks

.PHONY: bazelize
bazelize: install
	cd fixture/iOS && make bazelize

.PHONY: update-repo-enums
update-repo-enums:
	swift package plugin --allow-network-connections all --allow-writing-to-package-directory repo-enum
	
.PHONY: replace
replace: update-repo-enums
	cp Generated/*.swift Sources/BazelizeKit/BazelDep/
