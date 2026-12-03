# Where `make install` puts the binary: $(PREFIX)/bin. Use PREFIX=/usr/local (and sudo
# if the directory needs it) for a system-wide install.
PREFIX ?= $(HOME)/.local

.PHONY: install
install: release
	install -d "$(PREFIX)/bin"
	install -m 755 .build/release/bazelize "$(PREFIX)/bin/bazelize"

.PHONY: release
release:
	swift build -c release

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
