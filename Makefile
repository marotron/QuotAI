# Makefile

.PHONY: project test run preview dmg release
TEST_PROJECT_PREREQUISITE ?= project

project:
	xcodegen generate

test: $(TEST_PROJECT_PREREQUISITE)
	xcodebuild test -scheme QuotAI -destination 'platform=macOS' -quiet

run: project
	@xcodebuild -scheme QuotAI -configuration Debug -destination 'platform=macOS' -derivedDataPath .build build -quiet
	@open .build/Build/Products/Debug/QuotAI.app

# Kill → rebuild → relaunch the panel design-preview app in one step.
preview: project
	@xcodebuild -scheme QuotAIPanelPreview -configuration Debug -destination 'platform=macOS' build -quiet
	@pkill -x QuotAIPanelPreview 2>/dev/null || true
	@open ~/Library/Developer/Xcode/DerivedData/QuotAI-*/Build/Products/Debug/QuotAIPanelPreview.app

dmg: project
	@./Scripts/release/dmg.sh

release: test dmg
