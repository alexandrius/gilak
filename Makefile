.PHONY: build test app install run clean

build:
	swift build

test:
	swift test

app:
	./scripts/build_app.sh release

install:
	./scripts/install_app.sh

run:
	./scripts/run_app.sh release

clean:
	rm -rf .build dist
