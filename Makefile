SCHEME = nightbar
BUILD_DIR = .build
CONFIGURATION = Debug
APP_PATH = $(BUILD_DIR)/Build/Products/$(CONFIGURATION)/nightbar.app
RELEASE_APP = $(BUILD_DIR)/Build/Products/Release/nightbar.app
RELEASE_DIR = release

.PHONY: build run open kill clean release generate dev

generate:
	xcodegen generate

build: generate
	xcodebuild -project nightbar.xcodeproj \
		-scheme $(SCHEME) \
		-configuration $(CONFIGURATION) \
		-derivedDataPath $(BUILD_DIR) \
		build

run: build
	@pkill -x nightbar 2>/dev/null || true
	@sleep 0.3
	open "$(APP_PATH)"

open:
	@pkill -x nightbar 2>/dev/null || true
	@sleep 0.3
	open "$(APP_PATH)"

kill:
	@pkill -x nightbar 2>/dev/null || true
	@echo "nightbar stopped"

clean:
	xcodebuild -project nightbar.xcodeproj \
		-scheme $(SCHEME) \
		clean 2>/dev/null || true
	rm -rf $(BUILD_DIR) $(RELEASE_DIR)

release: generate
	xcodebuild -project nightbar.xcodeproj \
		-scheme $(SCHEME) \
		-configuration Release \
		-derivedDataPath $(BUILD_DIR) \
		build
	@mkdir -p $(RELEASE_DIR)
	@rm -rf $(RELEASE_DIR)/nightbar.app
	@cp -R "$(RELEASE_APP)" $(RELEASE_DIR)/
	@echo "✓ Built release/nightbar.app"
