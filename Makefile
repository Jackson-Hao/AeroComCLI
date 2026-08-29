.PHONY: build release test run clean output output-all darwin-arm64 linux-aarch64

build:
	swift build

release:
	swift build -c release

test:
	swift test

run:
	swift run aero-com

# Native kernel-arch → output/<kernel>-<arch>/aero-com
output:
	./scripts/build_output.sh host

# Every target this machine can produce
output-all:
	./scripts/build_output.sh all

darwin-arm64:
	./scripts/build_output.sh darwin-arm64

darwin-x86_64:
	./scripts/build_output.sh darwin-x86_64

linux-aarch64:
	./scripts/build_output.sh linux-aarch64

linux-x86_64:
	./scripts/build_output.sh linux-x86_64

clean:
	swift package clean
	rm -rf .build
	find output -mindepth 1 -not -name '.gitkeep' -exec rm -rf {} + 2>/dev/null || true
