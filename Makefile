# soft.gen: the generators.
#
#   make all         build, test, image and image.test (the default target)
#   make build       build ./bin/soft.gen
#   make test        go vet + go test
#   make lint        golangci-lint (.golangci.yaml), built by go run
#   make image       build the docker image (every language included)
#   make image.test  check the versions of the image
#   make publish     push the image (tags <VERSION> and latest)
#
# build, test, lint and image.test use the go installed (go, else go.exe), else go
# in a golang container (GOLANG_IMAGE).
#
# VERSION, the version of soft.gen ("soft.gen -v"), is computed from the Git
# state by version.sh (a Go pseudo-version such as
# v2.0.0-20261021125246-3166c30bb912, or the v2 tag of the commit).
#
# The version of a language ("soft.gen <language> -v"), the version of the
# runtime its templates target, is the VERSION file of its package, embedded
# in the binary: internal/lang/golang/VERSION follows soft.go,
# internal/lang/typescript/VERSION soft.ts. Every build has it, "go run
# .../cmd/soft.gen@v2.x" included.
#
#   make versions                    print the version of each language
#   make version.go                  print the version of a language
#   make version.go TO=v1.14.0       set it (then commit the VERSION file)

ifndef VERSION
VERSION := $(shell ./version.sh)
endif
LDFLAGS := -X main.Version=$(VERSION)
IMAGE ?= masagroup/soft.gen
# the languages, and the package of each one under internal/lang
LANGUAGES := go ts
lang.package.go := golang
lang.package.ts := typescript
# version.file returns the VERSION file of a language
version.file = internal/lang/$(lang.package.$(1))/VERSION
# the version of golangci-lint of `make lint`
GOLANGCI_LINT_VERSION := v2.15.0
# the golang image go runs in when it is not installed: its Go must support
# the go directive of go.mod
GOLANG_IMAGE ?= golang:1.27.4-alpine

# os detection
ifeq (${OS},Windows_NT)
WHICH := where
DEVNULL := NUL
else
WHICH := which
DEVNULL := /dev/null
endif

# detect go: go, else go.exe (the Windows Go, from wsl)
ifneq ($(shell $(WHICH) go 2>$(DEVNULL)),)
	GO := go
else ifneq ($(shell $(WHICH) go.exe 2>$(DEVNULL)),)
	GO := go.exe
endif

# without go, go runs in a golang container: this folder mounted read-write
# (bin/), the Go modules and the build cache in docker volumes kept between
# runs. It has no go.work (GOWORK=off) and no git (no VCS stamping, the
# version is in LDFLAGS).
ifndef GO
	GO := MSYS_NO_PATHCONV=1 docker run --rm \
		-v "$(CURDIR)":/src -w /src \
		-v soft.gen-gomod:/go/pkg/mod \
		-v soft.gen-gocache:/root/.cache/go-build \
		-e GOWORK=off -e GOFLAGS=-buildvcs=false \
		$(GOLANG_IMAGE) go
endif

.PHONY: all
all: build test image image.test

.PHONY: build
build:
	$(GO) build -ldflags "$(LDFLAGS)" -o bin/soft.gen ./cmd/soft.gen

.PHONY: versions
versions:
	@$(foreach lang,$(LANGUAGES),echo "$(lang) $$(cat $(call version.file,$(lang)))";)

.PHONY: $(addprefix version.,$(LANGUAGES))
# Without TO, prints the version of the language; with TO=vX.Y.Z, writes it in
# its VERSION file.
$(addprefix version.,$(LANGUAGES)): version.%:
	@if [ -z "$(TO)" ]; then echo "$* $$(cat $(call version.file,$*))"; exit 0; fi; \
	echo "$(TO)" | grep -Eq '^v[0-9]+\.[0-9]+\.[0-9]+$$' || { echo "TO=$(TO): expected vX.Y.Z"; exit 1; }; \
	echo "$(TO)" > $(call version.file,$*); \
	echo "$* $(TO) (in $(call version.file,$*))"

.PHONY: test
test:
	$(GO) vet ./...
	$(GO) test ./...

.PHONY: lint
# golangci-lint built by go run with the Go of make (the host, else the golang
# container)
lint:
	$(GO) run github.com/golangci/golangci-lint/v2/cmd/golangci-lint@$(GOLANGCI_LINT_VERSION) run ./...

.PHONY: image
image:
	docker build --build-arg VERSION=$(VERSION) --tag $(IMAGE) .

.PHONY: image.test
# The version of soft.gen, then the version of each language, which must be
# the one of the sources ("soft.gen go version: v1.13.1").
image.test:
	@version=$$(docker run --rm $(IMAGE) -v); \
	expected="soft.gen version: $(VERSION)"; \
	if [ "$$version" != "$$expected" ]; then echo "image: got '$$version', expected '$$expected'"; exit 1; fi; \
	echo "image: $$version"
	@for lang in $(LANGUAGES); do \
		expected=$$($(GO) run ./cmd/soft.gen $$lang -v) || exit 1; \
		version=$$(docker run --rm $(IMAGE) $$lang -v) || exit 1; \
		if [ "$$version" != "$$expected" ]; then echo "image: got '$$version', expected '$$expected'"; exit 1; fi; \
		echo "image: $$version"; \
	done

.PHONY: publish
publish:
	docker tag $(IMAGE) $(IMAGE):$(VERSION)
	docker push $(IMAGE):$(VERSION)
	docker push $(IMAGE):latest
