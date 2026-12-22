# ProfitKing developer commands. Override the simulator with: make test SIM="iPhone 17 Pro"
PROJECT     := ProfitKing.xcodeproj
SCHEME      := ProfitKing
SIM         ?= iPhone 17
DESTINATION ?= platform=iOS Simulator,name=$(SIM)
DERIVED     := build/DerivedData
BUNDLE_ID   := Rajendran-Eshwaran.ProfitKing
APP         := $(DERIVED)/Build/Products/Debug-iphonesimulator/ProfitKing.app

# Ad-hoc "Sign to Run Locally": no certificate or team needed (works on CI), and unlike
# CODE_SIGNING_ALLOWED=NO it keeps Keychain access, which the app needs for API keys.
SIGNING     := CODE_SIGN_IDENTITY=- CODE_SIGN_STYLE=Manual DEVELOPMENT_TEAM=

XCODEBUILD  := xcodebuild -project $(PROJECT) -scheme $(SCHEME) \
               -destination '$(DESTINATION)' -derivedDataPath $(DERIVED) \
               $(SIGNING)
# Pipe through xcbeautify when it is installed; plain output otherwise.
PRETTY      := $(shell command -v xcbeautify >/dev/null 2>&1 && echo "| xcbeautify" || echo "")

.PHONY: help build test test-one run clean

help:
	@echo "make build                     Build the app for the simulator"
	@echo "make test                      Run all unit tests"
	@echo "make test-one ONLY=Suite/testName  Run one suite or test"
	@echo "make run                       Build, install and launch in the simulator"
	@echo "make clean                     Delete build output"

build:
	set -o pipefail && $(XCODEBUILD) build $(PRETTY)

test:
	set -o pipefail && $(XCODEBUILD) test $(PRETTY)

test-one:
	@test -n "$(ONLY)" || { echo "Usage: make test-one ONLY=Suite[/testName]"; exit 1; }
	@# Swift Testing IDs end in "()"; without it the filter silently matches nothing.
	set -o pipefail; t='$(ONLY)'; \
	case "$$t" in */*[!\)]) t="$$t()";; esac; \
	$(XCODEBUILD) test -only-testing:"ProfitKingTests/$$t" $(PRETTY)

run: build
	xcrun simctl boot "$(SIM)" 2>/dev/null || true
	open -a Simulator
	xcrun simctl install "$(SIM)" "$(APP)"
	xcrun simctl launch "$(SIM)" $(BUNDLE_ID)

clean:
	rm -rf build
