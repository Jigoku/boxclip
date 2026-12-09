# Boxclip builds, written to dist/
#
#   make                  dist/boxclip-<version>.love: runs wherever LOVE is installed
#                         (LICENSE.md and docs/all-licenses.txt go in it, and in the Windows zips)
#   make win32 / win64    standalone Windows builds (downloads LOVE, needs wget)
#   make all              all of the above
#   make clean            remove dist/

APP_NAME = boxclip
# the game's version, from src/conf.lua
APP_VERSION := $(shell sed -n 's/^version *= *"\(.*\)"/\1/p' src/conf.lua)

# the LOVE release bundled into the Windows builds
LOVE_VERSION = 11.5
LOVE_URL = https://github.com/love2d/love/releases/download/$(LOVE_VERSION)

LOVE_FILE = dist/$(APP_NAME)-$(APP_VERSION).love

.PHONY: portable all submodules win32 win64 clean

portable: submodules
	@mkdir -p dist
	@rm -f $(LOVE_FILE)
	cd src && zip -9 -q -r ../$(LOVE_FILE) . -x '*.git*'
	zip -9 -q -j $(LOVE_FILE) LICENSE.md docs/all-licenses.txt
	@echo "built $(LOVE_FILE)"

all: portable win32 win64

# HC and STALKER-X are git submodules; the game does not run without them
submodules:
	@test -f src/game/HC/init.lua && test -f src/game/STALKER-X/Camera.lua || \
		{ echo "HC or STALKER-X is missing: run git submodule update --init --recursive"; exit 1; }

# LOVE's exe with the .love appended, zipped with LOVE's dlls
win32 win64: portable
	@mkdir -p dist/$@
	cd dist/$@ && \
		wget -q -N $(LOVE_URL)/love-$(LOVE_VERSION)-$@.zip && \
		rm -rf love-$(LOVE_VERSION)-$@ && \
		unzip -q love-$(LOVE_VERSION)-$@.zip && \
		cd love-$(LOVE_VERSION)-$@ && \
		cat love.exe ../../$(APP_NAME)-$(APP_VERSION).love > $(APP_NAME)-$(APP_VERSION)-$@.exe && \
		rm -f love.exe && \
		cp ../../../LICENSE.md ../../../docs/all-licenses.txt . && \
		rm -f ../$(APP_NAME)-$(APP_VERSION)-$@.zip && \
		zip -9 -q -r ../$(APP_NAME)-$(APP_VERSION)-$@.zip .
	@echo "built dist/$@/$(APP_NAME)-$(APP_VERSION)-$@.zip"

clean:
	rm -rf dist
