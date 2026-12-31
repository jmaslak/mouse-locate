# Copyright (c) 2026 Joelle Maslak
# SPDX-License-Identifier: Artistic-2.0

# make            build build/MouseLocate.app
# make install    build, copy to /Applications, and (re)launch
# make uninstall  quit and remove the installed app
# make notarize   build, notarize with Apple, and write build/MouseLocate-<version>.zip to share
#
# Overrides:
#   INSTALL_DIR=$HOME/Applications   install somewhere else
#   SIGN_ID=-                        ad-hoc signature, no certificate needed (this Mac only)
#   NOTARY_PROFILE=name              keychain profile made by `xcrun notarytool store-credentials`

NAME        := MouseLocate
APP         := build/$(NAME).app
ICON        := build/AppIcon.icns
INSTALL_DIR ?= /Applications
INSTALLED   := $(INSTALL_DIR)/$(NAME).app
SIGN_ID     ?= Developer ID Application: Joelle Maslak (W4N44UL2HH)
NOTARY_PROFILE ?= mouse-locate
VERSION     := $(shell plutil -extract CFBundleShortVersionString raw Info.plist)
DIST        := build/$(NAME)-$(VERSION).zip
MIN_MACOS   := $(shell plutil -extract LSMinimumSystemVersion raw Info.plist)
TARGET      := $(shell uname -m)-apple-macosx$(MIN_MACOS)

.PHONY: app install uninstall notarize quit clean

app: $(ICON)
	rm -rf "$(APP)"
	mkdir -p "$(APP)/Contents/MacOS" "$(APP)/Contents/Resources"
	cp $(ICON) LICENSE "$(APP)/Contents/Resources/"
	cp Info.plist "$(APP)/Contents/Info.plist"
	swiftc -O -target $(TARGET) main.swift -o "$(APP)/Contents/MacOS/$(NAME)"
	codesign --force --options runtime --sign "$(SIGN_ID)" "$(APP)"

$(ICON): icon.swift
	mkdir -p build/AppIcon.iconset
	swift icon.swift build/AppIcon.iconset
	iconutil -c icns build/AppIcon.iconset -o $@

install: app quit
	mkdir -p "$(INSTALL_DIR)"
	rm -rf "$(INSTALLED)"
	ditto "$(APP)" "$(INSTALLED)"
	open "$(INSTALLED)"

uninstall: quit
	rm -rf "$(INSTALLED)"

# The upload is a throwaway zip: the ticket is stapled to the app afterwards, so
# the zip to share has to be made last. If Apple rejects the app, stapling fails.
notarize: app
	rm -f "$(DIST)" build/upload.zip
	ditto -c -k --keepParent "$(APP)" build/upload.zip
	xcrun notarytool submit build/upload.zip --keychain-profile "$(NOTARY_PROFILE)" --wait
	rm -f build/upload.zip
	xcrun stapler staple "$(APP)"
	spctl --assess --type execute --verbose "$(APP)"
	ditto -c -k --keepParent "$(APP)" "$(DIST)"
	@echo "Ready to share: $(DIST)"

# Wait for exit, so `open` starts the new copy instead of finding the old one.
quit:
	@pkill -x $(NAME) || true
	@for i in 1 2 3 4 5 6 7 8 9 10; do \
		pgrep -x $(NAME) >/dev/null || exit 0; sleep 0.2; \
	done; echo "$(NAME) did not quit" >&2; exit 1

clean:
	rm -rf build
