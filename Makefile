TRACKING_GIT_REPO ?= AthenZ/athenz
TRACKING_GIT_REPO := $(or $(TRACKING_GIT_REPO),AthenZ/athenz)
TRACKING_GIT_URL ?= https://github.com/$(TRACKING_GIT_REPO).git
TRACKING_GIT_URL := $(or $(TRACKING_GIT_URL),https://github.com/$(TRACKING_GIT_REPO).git)
TRACKING_GIT_BRANCH ?=
TRACKING_GIT_REF ?= $(TRACKING_GIT_BRANCH)
TRACKING_GIT_REF := $(or $(TRACKING_GIT_REF),$(TRACKING_GIT_BRANCH))
TRACKING_GIT_FORCE_CHECKOUT ?= false
TRACKING_VERSION_TAG_PREFIX ?= v
TRACKING_DOCKER_TAG_PREFIX ?= source
VERSION_ORIGIN := $(origin VERSION)
TRACKING_POM_VERSION = $(eval TRACKING_POM_VERSION := $(shell sed -n -E 's/.*<version>([0-9]+\.[0-9]+\.[0-9]+[^<]*)<\/version>.*/\1/p' athenz/pom.xml 2>/dev/null | head -n1))$(TRACKING_POM_VERSION)
TRACKING_LATEST_RELEASE_VERSION = $(eval TRACKING_LATEST_RELEASE_VERSION := $(shell curl -s https://api.github.com/repos/$(TRACKING_GIT_REPO)/releases/latest | sed -n 's/.*"tag_name": "$(TRACKING_VERSION_TAG_PREFIX)\([^"]*\)".*/\1/p'))$(TRACKING_LATEST_RELEASE_VERSION)
ifeq ($(TRACKING_GIT_REF),)
VERSION ?= $(TRACKING_LATEST_RELEASE_VERSION)
else ifeq ($(VERSION),)
VERSION = $(TRACKING_POM_VERSION)
endif
TRACKING_GIT_CHECKOUT_REF = $(if $(TRACKING_GIT_REF),$(TRACKING_GIT_REF),$(TRACKING_VERSION_TAG_PREFIX)$(VERSION))
TRACKING_GIT_REPO_TAG := $(shell slug=`printf '%s' '$(TRACKING_GIT_REPO)' | sed -E 's@^https?://github.com/@@; s@\.git$$@@; s@[^A-Za-z0-9_.-]+@-@g; s@^[.-]+@@; s@[.-]+$$@@' | cut -c1-32`; if [ -n "$$slug" ]; then printf '%s' "$$slug"; else printf 'repo'; fi)
TRACKING_GIT_REF_TAG := $(shell slug=`printf '%s' '$(TRACKING_GIT_REF)' | sed -E 's@^refs/heads/@@; s@^refs/tags/@@; s@[^A-Za-z0-9_.-]+@-@g; s@^[.-]+@@; s@[.-]+$$@@' | cut -c1-48`; if [ -n "$$slug" ]; then printf '%s' "$$slug"; else printf 'ref'; fi)
TRACKING_DOCKER_TAG = $(TRACKING_DOCKER_TAG_PREFIX)-$(TRACKING_GIT_REPO_TAG)-$(TRACKING_GIT_REF_TAG)-v$(VERSION)-$(VCS_REF)

ifeq ($(DOCKER_TAG),)
ifneq ($(TRACKING_GIT_REF),)
DOCKER_TAG = :$(TRACKING_DOCKER_TAG)
else ifneq ($(filter command line environment environment override,$(VERSION_ORIGIN)),)
DOCKER_TAG = :v$(VERSION)
else
DOCKER_TAG := :latest
endif
endif
LATEST_DOCKER_TAG_OPTION = $(if $(TRACKING_GIT_REF),,-t $$LATEST_IMAGE_NAME)

ifeq ($(PATCH),)
PATCH := true
endif

ifeq ($(PUSH),)
PUSH := true
endif
ifeq ($(PUSH),true)
PUSH_OPTION := --push
endif

# GID and UID of the default athenz:athenz user inside the container
GID=$(DOCKER_GID)
UID=$(DOCKER_UID)
GID_ARG := $(if $(GID),--build-arg GID=$(GID),--build-arg GID)
UID_ARG := $(if $(UID),--build-arg UID=$(UID),--build-arg UID)

BUILD_DATE=$(shell date -u +'%Y-%m-%dT%H:%M:%SZ')
ifeq ($(VCS_REF),)
VCS_REF = $(eval VCS_REF := $(shell git -C athenz rev-parse --short HEAD 2>/dev/null))$(VCS_REF)
endif
ifeq ($(XPLATFORMS),)
XPLATFORMS := linux/amd64,linux/arm64
endif
XPLATFORM_ARGS := --platform=$(XPLATFORMS)
BUILDX_TAG_SUFFIX ?=
BUILDX_MANIFEST_SUFFIXES ?= amd64 arm64

BUILD_ARG = --build-arg 'BUILD_DATE=$(BUILD_DATE)' --build-arg 'VCS_REF=$(VCS_REF)' --build-arg 'VERSION=$(VERSION)' --build-arg 'TRACKING_GIT_REPO=$(TRACKING_GIT_REPO)' --build-arg 'TRACKING_GIT_URL=$(TRACKING_GIT_URL)' --build-arg 'TRACKING_GIT_REF=$(TRACKING_GIT_REF)'

ifeq ($(DOCKERIO_REGISTRY),)
DOCKERIO_REGISTRY=docker.io
endif

ifeq ($(GHCR_REGISTRY),)
GHCR_REGISTRY=ghcr.io
endif

ifeq ($(QUAYIO_REGISTRY),)
QUAYIO_REGISTRY=quay.io
endif

ifeq ($(AGENTGATEWAY_REGISTRY),)
AGENTGATEWAY_REGISTRY=$(GHCR_REGISTRY)/agentgateway
endif

ifeq ($(DOCKER_REGISTRY_OWNER),)
DOCKER_REGISTRY_OWNER=ctyano
endif

ifeq ($(DOCKER_REGISTRY),)
DOCKER_REGISTRY=$(GHCR_REGISTRY)/$(DOCKER_REGISTRY_OWNER)/
endif

ifeq ($(DOCKER_REGISTRY_MIRROR),)
DOCKER_REGISTRY_MIRROR=$(GHCR_REGISTRY)/athenz-community/
endif

ifeq ($(DOCKER_REGISTRY_EXTERNAL),)
DOCKER_REGISTRY_EXTERNAL=$(GHCR_REGISTRY)/ctyano/
endif

ifeq ($(ATHENZ_IMAGE_TAG),)
ATHENZ_IMAGE_TAG=latest
endif

export DOCKERIO_REGISTRY GHCR_REGISTRY QUAYIO_REGISTRY AGENTGATEWAY_REGISTRY
export DOCKER_REGISTRY DOCKER_REGISTRY_EXTERNAL ATHENZ_IMAGE_TAG

ifeq ($(DOCKER_CACHE),)
DOCKER_CACHE=false
endif

JDK_IMAGE := $(DOCKERIO_REGISTRY)/library/openjdk:22-slim-bullseye

ifeq ($(GOOS),)
GOOS=$(shell go env GOOS | sed -e "s/'//g")
export GOPATH
endif

ifeq ($(GOARCH),)
GOARCH=$(shell go env GOARCH | sed -e "s/'//g")
export GOPATH
endif

ifeq ($(GOPATH),)
GOPATH=$(shell go env GOPATH | sed -e "s/'//g")
export GOPATH
endif

ifeq ($(GOCACHE),)
GOCACHE=$(shell go env GOCACHE | sed -e "s/'//g")
export GOCACHE
endif

.PHONY: assert-version assert-version-value build buildx buildx-manifest checkout checkout-source checkout-version print-tracking-docker-tag submodule-initialize submodule-update version

.SILENT: version

build: build-athenz-db build-athenz-zms-server build-athenz-zts-server build-athenz-cli build-athenz-ui build-athenz-zms-syncer

build-athenz-db: assert-version
	IMAGE_NAME=$(DOCKER_REGISTRY)athenz-db$(DOCKER_TAG); \
	LATEST_IMAGE_NAME=$(DOCKER_REGISTRY)athenz-db:latest; \
	DOCKERFILE_PATH=./docker/db/Dockerfile; \
	test $(DOCKER_CACHE) && DOCKER_CACHE_OPTION="--cache-from $$IMAGE_NAME"; \
	docker build $(BUILD_ARG) $(GID_ARG) $(UID_ARG) $$DOCKER_CACHE_OPTION -t $$IMAGE_NAME $(LATEST_DOCKER_TAG_OPTION) -f $$DOCKERFILE_PATH .

build-athenz-zms-server: build-java
	IMAGE_NAME=$(DOCKER_REGISTRY)athenz-zms-server$(DOCKER_TAG); \
	LATEST_IMAGE_NAME=$(DOCKER_REGISTRY)athenz-zms-server:latest; \
	DOCKERFILE_PATH=./docker/zms/Dockerfile; \
	test $(DOCKER_CACHE) && DOCKER_CACHE_OPTION="--cache-from $$IMAGE_NAME"; \
	docker build $(BUILD_ARG) $(GID_ARG) $(UID_ARG) $$DOCKER_CACHE_OPTION -t $$IMAGE_NAME $(LATEST_DOCKER_TAG_OPTION) -f $$DOCKERFILE_PATH .

build-athenz-zts-server: build-java
	IMAGE_NAME=$(DOCKER_REGISTRY)athenz-zts-server$(DOCKER_TAG); \
	LATEST_IMAGE_NAME=$(DOCKER_REGISTRY)athenz-zts-server:latest; \
	DOCKERFILE_PATH=./docker/zts/Dockerfile; \
	test $(DOCKER_CACHE) && DOCKER_CACHE_OPTION="--cache-from $$IMAGE_NAME"; \
	docker build $(BUILD_ARG) $(GID_ARG) $(UID_ARG) $$DOCKER_CACHE_OPTION -t $$IMAGE_NAME $(LATEST_DOCKER_TAG_OPTION) -f $$DOCKERFILE_PATH .

build-athenz-zms-syncer: build-java
	IMAGE_NAME=$(DOCKER_REGISTRY)athenz-zms-syncer$(DOCKER_TAG); \
	LATEST_IMAGE_NAME=$(DOCKER_REGISTRY)athenz-zms-syncer:latest; \
	DOCKERFILE_PATH=./docker/zms-syncer/Dockerfile; \
	test $(DOCKER_CACHE) && DOCKER_CACHE_OPTION="--cache-from $$IMAGE_NAME"; \
	docker build $(BUILD_ARG) $(GID_ARG) $(UID_ARG) $$DOCKER_CACHE_OPTION -t $$IMAGE_NAME $(LATEST_DOCKER_TAG_OPTION) -f $$DOCKERFILE_PATH .

build-athenz-ui: assert-version
	IMAGE_NAME=$(DOCKER_REGISTRY)athenz-ui$(DOCKER_TAG); \
	LATEST_IMAGE_NAME=$(DOCKER_REGISTRY)athenz-ui:latest; \
	DOCKERFILE_PATH=./docker/ui/Dockerfile; \
	test $(DOCKER_CACHE) && DOCKER_CACHE_OPTION="--cache-from $$IMAGE_NAME"; \
	docker build $(BUILD_ARG) $(GID_ARG) $(UID_ARG) $$DOCKER_CACHE_OPTION -t $$IMAGE_NAME $(LATEST_DOCKER_TAG_OPTION) -f $$DOCKERFILE_PATH .

build-athenz-cli: assert-version
	IMAGE_NAME=$(DOCKER_REGISTRY)athenz-cli$(DOCKER_TAG); \
	LATEST_IMAGE_NAME=$(DOCKER_REGISTRY)athenz-cli:latest; \
	DOCKERFILE_PATH=./docker/cli/Dockerfile; \
	test $(DOCKER_CACHE) && DOCKER_CACHE_OPTION="--cache-from $$IMAGE_NAME"; \
	docker build $(BUILD_ARG) $(GID_ARG) $(UID_ARG) $$DOCKER_CACHE_OPTION -t $$IMAGE_NAME $(LATEST_DOCKER_TAG_OPTION) -f $$DOCKERFILE_PATH .

buildx: buildx-athenz-db buildx-athenz-zms-server buildx-athenz-zts-server buildx-athenz-cli buildx-athenz-ui buildx-athenz-zms-syncer

define BUILDX_CREATE_MANIFEST
	IMAGE_NAME=$(DOCKER_REGISTRY)$(1)$(DOCKER_TAG); \
	LATEST_IMAGE_NAME=$(DOCKER_REGISTRY)$(1):latest; \
	IMAGE_SOURCES=""; \
	for suffix in $(BUILDX_MANIFEST_SUFFIXES); do \
		IMAGE_SOURCES="$$IMAGE_SOURCES $$IMAGE_NAME-$$suffix"; \
	done; \
	DOCKER_BUILDKIT=1 docker buildx imagetools create -t $$IMAGE_NAME $(LATEST_DOCKER_TAG_OPTION) $$IMAGE_SOURCES
endef

buildx-manifest: assert-version-value
	$(call BUILDX_CREATE_MANIFEST,athenz-db)
	$(call BUILDX_CREATE_MANIFEST,athenz-zms-server)
	$(call BUILDX_CREATE_MANIFEST,athenz-zts-server)
	$(call BUILDX_CREATE_MANIFEST,athenz-zms-syncer)
	$(call BUILDX_CREATE_MANIFEST,athenz-cli)
	$(call BUILDX_CREATE_MANIFEST,athenz-ui)

buildx-athenz-db: assert-version
	IMAGE_NAME=$(DOCKER_REGISTRY)athenz-db$(DOCKER_TAG)$(BUILDX_TAG_SUFFIX); \
	LATEST_IMAGE_NAME=$(DOCKER_REGISTRY)athenz-db:latest$(BUILDX_TAG_SUFFIX); \
	DOCKERFILE_PATH=./docker/db/Dockerfile; \
	DOCKER_BUILDKIT=1 docker buildx build $(BUILD_ARG) $(XPLATFORM_ARGS) $(PUSH_OPTION) $(GID_ARG) $(UID_ARG) --cache-from $$IMAGE_NAME -t $$IMAGE_NAME $(LATEST_DOCKER_TAG_OPTION) -f $$DOCKERFILE_PATH .

buildx-athenz-zms-server: build-java
	IMAGE_NAME=$(DOCKER_REGISTRY)athenz-zms-server$(DOCKER_TAG)$(BUILDX_TAG_SUFFIX); \
	LATEST_IMAGE_NAME=$(DOCKER_REGISTRY)athenz-zms-server:latest$(BUILDX_TAG_SUFFIX); \
	DOCKERFILE_PATH=./docker/zms/Dockerfile; \
	DOCKER_BUILDKIT=1 docker buildx build $(BUILD_ARG) $(XPLATFORM_ARGS) $(PUSH_OPTION) $(GID_ARG) $(UID_ARG) --cache-from $$IMAGE_NAME -t $$IMAGE_NAME $(LATEST_DOCKER_TAG_OPTION) -f $$DOCKERFILE_PATH .

buildx-athenz-zts-server: build-java
	IMAGE_NAME=$(DOCKER_REGISTRY)athenz-zts-server$(DOCKER_TAG)$(BUILDX_TAG_SUFFIX); \
	LATEST_IMAGE_NAME=$(DOCKER_REGISTRY)athenz-zts-server:latest$(BUILDX_TAG_SUFFIX); \
	DOCKERFILE_PATH=./docker/zts/Dockerfile; \
	DOCKER_BUILDKIT=1 docker buildx build $(BUILD_ARG) $(XPLATFORM_ARGS) $(PUSH_OPTION) $(GID_ARG) $(UID_ARG) --cache-from $$IMAGE_NAME -t $$IMAGE_NAME $(LATEST_DOCKER_TAG_OPTION) -f $$DOCKERFILE_PATH .

buildx-athenz-zms-syncer: build-java
	IMAGE_NAME=$(DOCKER_REGISTRY)athenz-zms-syncer$(DOCKER_TAG)$(BUILDX_TAG_SUFFIX); \
	LATEST_IMAGE_NAME=$(DOCKER_REGISTRY)athenz-zms-syncer:latest$(BUILDX_TAG_SUFFIX); \
	DOCKERFILE_PATH=./docker/zms-syncer/Dockerfile; \
	DOCKER_BUILDKIT=1 docker buildx build $(BUILD_ARG) $(XPLATFORM_ARGS) $(PUSH_OPTION) $(GID_ARG) $(UID_ARG) --cache-from $$IMAGE_NAME -t $$IMAGE_NAME $(LATEST_DOCKER_TAG_OPTION) -f $$DOCKERFILE_PATH .

buildx-athenz-ui: assert-version
	IMAGE_NAME=$(DOCKER_REGISTRY)athenz-ui$(DOCKER_TAG)$(BUILDX_TAG_SUFFIX); \
	LATEST_IMAGE_NAME=$(DOCKER_REGISTRY)athenz-ui:latest$(BUILDX_TAG_SUFFIX); \
	DOCKERFILE_PATH=./docker/ui/Dockerfile; \
	DOCKER_BUILDKIT=1 docker buildx build $(BUILD_ARG) $(XPLATFORM_ARGS) $(PUSH_OPTION) $(GID_ARG) $(UID_ARG) --cache-from $$IMAGE_NAME -t $$IMAGE_NAME $(LATEST_DOCKER_TAG_OPTION) -f $$DOCKERFILE_PATH .

buildx-athenz-cli: assert-version
	IMAGE_NAME=$(DOCKER_REGISTRY)athenz-cli$(DOCKER_TAG)$(BUILDX_TAG_SUFFIX); \
	LATEST_IMAGE_NAME=$(DOCKER_REGISTRY)athenz-cli:latest$(BUILDX_TAG_SUFFIX); \
	DOCKERFILE_PATH=./docker/cli/Dockerfile; \
	DOCKER_BUILDKIT=1 docker buildx build $(BUILD_ARG) $(XPLATFORM_ARGS) $(PUSH_OPTION) $(GID_ARG) $(UID_ARG) --cache-from $$IMAGE_NAME -t $$IMAGE_NAME $(LATEST_DOCKER_TAG_OPTION) -f $$DOCKERFILE_PATH .

mirror-athenz-amd64-images:
	IMAGE=athenz-db; docker pull --platform linux/amd64 $(DOCKER_REGISTRY)$$IMAGE:latest && docker tag $(DOCKER_REGISTRY)$$IMAGE:latest $(DOCKER_REGISTRY_MIRROR)$$IMAGE:latest && docker push $(DOCKER_REGISTRY_MIRROR)$$IMAGE:latest
	IMAGE=athenz-zms-server; docker pull --platform linux/amd64 $(DOCKER_REGISTRY)$$IMAGE:latest && docker tag $(DOCKER_REGISTRY)$$IMAGE:latest $(DOCKER_REGISTRY_MIRROR)$$IMAGE:latest && docker push $(DOCKER_REGISTRY_MIRROR)$$IMAGE:latest
	IMAGE=athenz-zts-server; docker pull --platform linux/amd64 $(DOCKER_REGISTRY)$$IMAGE:latest && docker tag $(DOCKER_REGISTRY)$$IMAGE:latest $(DOCKER_REGISTRY_MIRROR)$$IMAGE:latest && docker push $(DOCKER_REGISTRY_MIRROR)$$IMAGE:latest
	IMAGE=athenz-ui; docker pull --platform linux/amd64 $(DOCKER_REGISTRY)$$IMAGE:latest && docker tag $(DOCKER_REGISTRY)$$IMAGE:latest $(DOCKER_REGISTRY_MIRROR)$$IMAGE:latest && docker push $(DOCKER_REGISTRY_MIRROR)$$IMAGE:latest
	IMAGE=athenz-cli; docker pull --platform linux/amd64 $(DOCKER_REGISTRY)$$IMAGE:latest && docker tag $(DOCKER_REGISTRY)$$IMAGE:latest $(DOCKER_REGISTRY_MIRROR)$$IMAGE:latest && docker push $(DOCKER_REGISTRY_MIRROR)$$IMAGE:latest
	IMAGE=k8s-athenz-sia; docker pull --platform linux/amd64 $(DOCKERIO_REGISTRY)/athenz/$$IMAGE:latest && docker tag $(DOCKERIO_REGISTRY)/athenz/$$IMAGE:latest $(DOCKER_REGISTRY_MIRROR)$$IMAGE:latest && docker push $(DOCKER_REGISTRY_MIRROR)$$IMAGE:latest
	IMAGE=athenz-plugins; docker pull --platform linux/amd64 $(DOCKER_REGISTRY_EXTERNAL)$$IMAGE:latest && docker tag $(DOCKER_REGISTRY_EXTERNAL)$$IMAGE:latest $(DOCKER_REGISTRY_MIRROR)$$IMAGE:latest && docker push $(DOCKER_REGISTRY_MIRROR)$$IMAGE:latest
	IMAGE=crypki-softhsm; docker pull --platform linux/amd64 $(DOCKER_REGISTRY_EXTERNAL)$$IMAGE:latest && docker tag $(DOCKER_REGISTRY_EXTERNAL)$$IMAGE:latest $(DOCKER_REGISTRY_MIRROR)$$IMAGE:latest && docker push $(DOCKER_REGISTRY_MIRROR)$$IMAGE:latest
	IMAGE=certsigner-envoy; docker pull --platform linux/amd64 $(DOCKER_REGISTRY_EXTERNAL)$$IMAGE:latest && docker tag $(DOCKER_REGISTRY_EXTERNAL)$$IMAGE:latest $(DOCKER_REGISTRY_MIRROR)$$IMAGE:latest && docker push $(DOCKER_REGISTRY_MIRROR)$$IMAGE:latest
	IMAGE=athenz-user-cert; docker pull --platform linux/amd64 $(DOCKER_REGISTRY_EXTERNAL)$$IMAGE:latest && docker tag $(DOCKER_REGISTRY_EXTERNAL)$$IMAGE:latest $(DOCKER_REGISTRY_MIRROR)$$IMAGE:latest && docker push $(DOCKER_REGISTRY_MIRROR)$$IMAGE:latest

patch: assert-version
	$(PATCH) && rsync -av --exclude=".gitkeep" patchfiles/* $(wildcard patchfiles/.versions/$(TRACKING_GIT_REPO_TAG)/$(VERSION)/*) athenz

build-java: patch install-rdl-tools
	mvn -B clean install \
		-f athenz/pom.xml \
		$(if $(TRACKING_GIT_REF),--also-make) \
		-Dproject.basedir=athenz \
		-Dproject.build.directory=athenz \
		-Dmaven.test.skip=true \
		-Djacoco.skip=true \
		-Dcheckstyle.skip \
		-pl core/zms \
		-pl core/zts \
		$(if $(wildcard athenz/core/msd/pom.xml),-pl core/msd) \
		-pl rdl/rdl-gen-athenz-java-model \
		-pl rdl/rdl-gen-athenz-java-client \
		-pl clients/java/zms \
		-pl clients/java/zts \
		-pl libs/java/auth_core \
		-pl libs/java/client_common \
		-pl libs/java/server_common \
		$(if $(filter 1.12.49,$(shell printf '%s\n' 1.12.49 '$(VERSION)' | sort -V | head -n1)),-pl libs/java/crypki) \
		-pl libs/java/syncer_common \
		-pl libs/java/server_aws_common \
		-pl libs/java/server_k8s_common \
		-pl libs/java/instance_provider \
		-pl libs/java/cert_refresher \
		-pl libs/java/dynamodb_client_factory \
		-pl rdl/rdl-gen-athenz-server \
		-pl servers/zms \
		-pl servers/zts \
		-pl containers/jetty \
		-pl assembly/zms \
		-pl assembly/zts \
		-pl libs/java/syncer_common \
		-pl libs/java/server_aws_common \
		-pl syncers/zms_aws_domain_syncer

build-go: assert-version install-rdl-tools
	go install github.com/ardielle/ardielle-go/...@master && \
	go install github.com/ardielle/ardielle-tools/...@master && \
	mkdir -p athenz/clients/go/zms/bin && \
	cp $$GOPATH/bin/rdl* athenz/clients/go/zms/bin/ && \
	mkdir -p athenz/clients/go/zts/bin && \
	cp $$GOPATH/bin/rdl* athenz/clients/go/zts/bin/ && \
	if [ -d athenz/clients/go/msd ]; then mkdir -p athenz/clients/go/msd/bin && cp $$GOPATH/bin/rdl* athenz/clients/go/msd/bin/; fi && \
	mvn -B install \
		-f athenz/pom.xml \
		-Dproject.basedir=athenz \
		-Dproject.build.directory=athenz \
		-Dmaven.test.skip=true \
		-Djacoco.skip=true \
		-pl core/zms \
		-pl core/zts \
		$(if $(wildcard athenz/core/msd/pom.xml),-pl core/msd) \
		-pl rdl/rdl-gen-athenz-go-model \
		-pl rdl/rdl-gen-athenz-go-client \
		-pl rdl/rdl-gen-athenz-java-model \
		-pl clients/go/zms \
		-pl clients/go/zts \
		$(if $(wildcard athenz/clients/go/msd/pom.xml),-pl clients/go/msd) \
		-pl libs/go/zmscli \
		-pl libs/go/athenzutils \
		-pl libs/go/athenzconf \
		-pl utils/zms-cli \
		-pl utils/athenz-conf \
		-pl utils/zts-accesstoken \
		-pl utils/zts-rolecert \
		-pl utils/zts-svccert \
		-pl assembly/utils

clean: checkout
	mvn -B clean \
		-f athenz/pom.xml \
		-Dproject.basedir=athenz \
		-Dproject.build.directory=athenz \
		-Dmaven.test.skip=true -Djacoco.skip=true \
		-Djacoco.skip=true

diff:
	@diff athenz patchfiles

checkout:
	@if [ -e athenz/.git ] && [ "$(TRACKING_GIT_FORCE_CHECKOUT)" = "true" ]; then git -C athenz checkout .; fi

submodule-initialize:
	@if [ ! -e athenz/.git ]; then \
		git clone "$(TRACKING_GIT_URL)" athenz; \
	else \
		git -C athenz remote set-url origin "$(TRACKING_GIT_URL)"; \
	fi

submodule-update: submodule-initialize
	@if [ "$(TRACKING_GIT_FORCE_CHECKOUT)" = "true" ]; then git -C athenz checkout .; fi
	@git -C athenz fetch --force --tags origin '+refs/heads/*:refs/remotes/origin/*'

checkout-source: submodule-update
	@set -eu; \
	checkout_option=""; \
	if [ "$(TRACKING_GIT_FORCE_CHECKOUT)" = "true" ]; then checkout_option="--force"; fi; \
	ref="$(TRACKING_GIT_CHECKOUT_REF)"; \
	if [ -z "$$ref" ] || [ "$$ref" = "$(TRACKING_VERSION_TAG_PREFIX)" ]; then \
		echo "TRACKING_GIT_REF or VERSION is required" >&2; \
		exit 1; \
	fi; \
	target="$$ref"; \
	if [ -n "$(TRACKING_GIT_REF)" ] && git -C athenz fetch --force --tags origin "$$ref"; then \
		target=FETCH_HEAD; \
	fi; \
	if [ "$(TRACKING_GIT_FORCE_CHECKOUT)" != "true" ] && [ -n "$$(git -C athenz status --porcelain)" ]; then \
		if [ "$$(git -C athenz rev-parse HEAD)" = "$$(git -C athenz rev-parse --verify "$${target}^{commit}")" ]; then \
			exit 0; \
		fi; \
		echo "athenz has local changes and does not match the requested ref; commit/stash them before checkout" >&2; \
		exit 1; \
	fi; \
	git -C athenz checkout $$checkout_option "$$target"

assert-version: checkout-source
	@$(MAKE) --no-print-directory assert-version-value

assert-version-value:
	@if [ -z "$(VERSION)" ]; then \
		echo "VERSION is required; set VERSION or make sure athenz/pom.xml contains a release version" >&2; \
		exit 1; \
	fi

checkout-version: checkout-source

version: assert-version
	@echo "Version: $(VERSION)"
	@echo "Tracking Git Repository: $(TRACKING_GIT_REPO)"
	@echo "Tracking Git Ref: $(TRACKING_GIT_CHECKOUT_REF)"
	@echo "Docker Tag: $(DOCKER_TAG)"

print-tracking-docker-tag: assert-version-value
	@printf '%s\n' '$(TRACKING_DOCKER_TAG)'

install-pathman:
	test -x "$$HOME/.local/bin/pathman" \
|| curl -fsSL https://webi.sh/pathman | sh ; \
printf '%s\n' ":$$PATH:" | grep -q "$$HOME/.local/bin" \
|| export PATH="$$PATH:$$HOME/.local/bin"

install-golang: install-pathman
	which go \
|| (curl -sf https://webi.sh/golang | sh \
&& ~/.local/bin/pathman add ~/.local/bin \
|| export PATH="$$PATH:$$HOME/.local/bin")

install-jq: install-pathman
	which jq \
|| (curl -sf https://webi.sh/jq | sh \
&& ~/.local/bin/pathman add ~/.local/bin \
|| export PATH="$$PATH:$$HOME/.local/bin")

install-yq: install-pathman
	which yq \
|| (curl -sf https://webi.sh/yq | sh \
&& ~/.local/bin/pathman add ~/.local/bin \
|| export PATH="$$PATH:$$HOME/.local/bin")

install-step: install-pathman
	which step \
|| (STEP_VERSION=$$(curl -sf https://api.github.com/repos/smallstep/cli/releases | jq -r .[].tag_name | grep -E '^v[0-9]*.[0-9]*.[0-9]*$$' | head -n1 | sed -e 's/.*v\([0-9]*.[0-9]*.[0-9]*\).*/\1/g') \
; curl -fL "https://github.com/smallstep/cli/releases/download/v$${STEP_VERSION}/step_$(GOOS)_$${STEP_VERSION}_$(GOARCH).tar.gz" | tar -xz -C ~/.local/bin/ \
&& ln -sf ~/.local/bin/step_$${STEP_VERSION}/bin/step ~/.local/bin/step \
&& ~/.local/bin/pathman add ~/.local/bin \
|| export PATH="$$PATH:$$HOME/.local/bin")

install-parsers: install-jq install-yq install-step

install-kustomize: install-pathman
	which kustomize \
|| (cd ~/.local/bin \
&& curl "https://raw.githubusercontent.com/kubernetes-sigs/kustomize/master/hack/install_kustomize.sh" | bash \
&& ~/.local/bin/pathman add ~/.local/bin \
|| export PATH="$$PATH:$$HOME/.local/bin")

install-rdl-tools: install-golang
	go install github.com/ardielle/ardielle-go/...@master && \
	go install github.com/ardielle/ardielle-tools/...@master && \
	export PATH=$$PATH:$$GOPATH/bin
	mkdir -p athenz/clients/go/zms/bin && \
	cp $$GOPATH/bin/rdl* athenz/clients/go/zms/bin/ && \
	mkdir -p athenz/clients/go/zts/bin && \
	cp $$GOPATH/bin/rdl* athenz/clients/go/zts/bin/ && \
	if [ -d athenz/clients/go/msd ]; then mkdir -p athenz/clients/go/msd/bin && cp $$GOPATH/bin/rdl* athenz/clients/go/msd/bin/; fi && \
	chmod a+x athenz/clients/go/*/bin/*

clean-certificates:
	rm -rf keys certs

generate-ca:
	mkdir keys certs ||:
	openssl genrsa -out keys/ca.private.pem 4096
	openssl rsa -pubout -in keys/ca.private.pem -out keys/ca.public.pem
	openssl req -new -x509 -days 99999 -config openssl/ca.openssl.config -extensions ext_req -key keys/ca.private.pem -out certs/ca.cert.pem
	cp certs/ca.cert.pem certs/selfsign.ca.cert.pem

generate-zms: generate-ca
	mkdir keys certs ||:
	openssl genrsa -out keys/zms.private.pem 4096
	openssl rsa -pubout -in keys/zms.private.pem -out keys/zms.public.pem
	openssl req -config openssl/zms.openssl.config -new -key keys/zms.private.pem -out certs/zms.csr.pem -extensions ext_req
	openssl x509 -req -in certs/zms.csr.pem -CA certs/ca.cert.pem -CAkey keys/ca.private.pem -CAcreateserial -out certs/zms.cert.pem -days 99999 -extfile openssl/zms.openssl.config -extensions ext_req
	openssl verify -CAfile certs/ca.cert.pem certs/zms.cert.pem
	@#openssl pkcs12 -export -noiter -out certs/zms_keystore.pkcs12 -in certs/zms.cert.pem -inkey keys/zms.private.pem -password pass:athenz
	@#keytool -import -noprompt -file certs/ca.cert.pem -alias ca -keystore certs/zms_truststore.jks -storepass athenz
	@#keytool --list -keystore certs/zms_truststore.jks -storepass athenz

generate-zts: generate-zms
	mkdir keys certs ||:
	openssl genrsa -out keys/zts.private.pem 4096
	openssl rsa -pubout -in keys/zts.private.pem -out keys/zts.public.pem
	openssl req -config openssl/zts.openssl.config -new -key keys/zts.private.pem -out certs/zts.csr.pem -extensions ext_req
	openssl x509 -req -in certs/zts.csr.pem -CA certs/ca.cert.pem -CAkey keys/ca.private.pem -CAcreateserial -out certs/zts.cert.pem -days 99999 -extfile openssl/zts.openssl.config -extensions ext_req
	openssl verify -CAfile certs/ca.cert.pem certs/zts.cert.pem
	@#openssl pkcs12 -export -noiter -out certs/zts_keystore.pkcs12 -in certs/zts.cert.pem -inkey keys/zts.private.pem -password pass:athenz
	@#openssl pkcs12 -export -noiter -out certs/zms_client_keystore.pkcs12 -in certs/zts.cert.pem -inkey keys/zts.private.pem -password pass:athenz
	@#openssl pkcs12 -export -noiter -out certs/zts_signer_keystore.pkcs12 -in certs/ca.cert.pem -inkey keys/ca.private.pem -password pass:athenz
	@#keytool -import -noprompt -file certs/ca.cert.pem -alias ca -keystore certs/zts_truststore.jks -storepass athenz
	@#keytool -import -noprompt -file certs/ca.cert.pem -alias ca -keystore certs/zms_client_truststore.jks -storepass athenz
	@#keytool --list -keystore certs/zts_truststore.jks -storepass athenz

generate-admin: generate-ca
	mkdir keys certs ||:
	openssl genrsa -out keys/athenz_admin.private.pem 4096
	openssl rsa -pubout -in keys/athenz_admin.private.pem -out keys/athenz_admin.public.pem
	openssl req -config openssl/athenz_admin.openssl.config -new -key keys/athenz_admin.private.pem -out certs/athenz_admin.csr.pem -extensions ext_req
	openssl x509 -req -in certs/athenz_admin.csr.pem -CA certs/ca.cert.pem -CAkey keys/ca.private.pem -CAcreateserial -out certs/athenz_admin.cert.pem -days 99999 -extfile openssl/athenz_admin.openssl.config -extensions ext_req
	openssl verify -CAfile certs/ca.cert.pem certs/athenz_admin.cert.pem

generate-ui: generate-ca
	mkdir keys certs ||:
	openssl genrsa -out keys/ui.private.pem 4096
	openssl rsa -pubout -in keys/ui.private.pem -out keys/ui.public.pem
	openssl req -config openssl/ui.openssl.config -new -key keys/ui.private.pem -out certs/ui.csr.pem -extensions ext_req
	openssl x509 -req -in certs/ui.csr.pem -CA certs/ca.cert.pem -CAkey keys/ca.private.pem -CAcreateserial -out certs/ui.cert.pem -days 99999 -extfile openssl/ui.openssl.config -extensions ext_req
	openssl verify -CAfile certs/ca.cert.pem certs/ui.cert.pem

generate-identityprovider: generate-ca
	mkdir keys certs ||:
	openssl genrsa -out keys/identityprovider.private.pem 4096
	openssl rsa -pubout -in keys/identityprovider.private.pem -out keys/identityprovider.public.pem

generate-crypki: generate-ca
	mkdir keys certs ||:
	openssl genrsa -out keys/crypki.private.pem 4096
	openssl req -config openssl/crypki.openssl.config -new -key keys/crypki.private.pem -out certs/crypki.csr.pem -extensions ext_req
	openssl x509 -req -in certs/crypki.csr.pem -CA certs/ca.cert.pem -CAkey keys/ca.private.pem -CAcreateserial -out certs/crypki.cert.pem -days 99999 -extfile openssl/crypki.openssl.config -extensions ext_req
	openssl verify -CAfile certs/ca.cert.pem certs/crypki.cert.pem

generate-idp: generate-ca
	mkdir keys certs ||:
	openssl genrsa -out keys/idp.private.pem 4096
	openssl req -config openssl/idp.openssl.config -new -key keys/idp.private.pem -out certs/idp.csr.pem -extensions ext_req
	openssl x509 -req -in certs/idp.csr.pem -CA certs/ca.cert.pem -CAkey keys/ca.private.pem -CAcreateserial -out certs/idp.cert.pem -days 99999 -extfile openssl/idp.openssl.config -extensions ext_req
	openssl verify -CAfile certs/ca.cert.pem certs/idp.cert.pem

generate-zms-syncer: generate-ca
	mkdir keys certs ||:
	openssl genrsa -out keys/zms-syncer.private.pem 4096
	openssl rsa -pubout -in keys/zms-syncer.private.pem -out keys/zms-syncer.public.pem
	openssl req -config openssl/zms-syncer.openssl.config -new -key keys/zms-syncer.private.pem -out certs/zms-syncer.csr.pem -extensions ext_req
	openssl x509 -req -in certs/zms-syncer.csr.pem -CA certs/ca.cert.pem -CAkey keys/ca.private.pem -CAcreateserial -out certs/zms-syncer.cert.pem -days 99999 -extfile openssl/zms-syncer.openssl.config -extensions ext_req
	openssl verify -CAfile certs/ca.cert.pem certs/zms-syncer.cert.pem

generate-certificates: generate-ca generate-zms generate-zts generate-admin generate-ui generate-identityprovider generate-crypki generate-idp generate-zms-syncer

clean-kubernetes-athenz: clean-certificates
	@DOCKER_REGISTRY=$(DOCKER_REGISTRY) $(MAKE) -C kubernetes clean

clean-kubernetes-vault:
	@DOCKER_REGISTRY=$(DOCKER_REGISTRY) $(MAKE) -C kubernetes clean-vault

load-docker-images: load-docker-images-internal load-docker-images-external

load-docker-images-internal:
	docker pull $(DOCKER_REGISTRY)athenz-db:$(ATHENZ_IMAGE_TAG)
	docker pull $(DOCKER_REGISTRY)athenz-zms-server:$(ATHENZ_IMAGE_TAG)
	docker pull $(DOCKER_REGISTRY)athenz-zts-server:$(ATHENZ_IMAGE_TAG)
	docker pull $(DOCKER_REGISTRY)athenz-cli:$(ATHENZ_IMAGE_TAG)
	docker pull $(DOCKER_REGISTRY)athenz-ui:$(ATHENZ_IMAGE_TAG)
	docker pull $(DOCKER_REGISTRY)athenz-zms-syncer:$(ATHENZ_IMAGE_TAG)

load-docker-images-external:
	docker pull $(DOCKER_REGISTRY_EXTERNAL)athenz-plugins:latest
	docker pull $(DOCKER_REGISTRY_EXTERNAL)athenz-user-cert:latest
	docker pull $(DOCKER_REGISTRY_EXTERNAL)certsigner-envoy:latest
	docker pull $(DOCKER_REGISTRY_EXTERNAL)crypki-softhsm:latest
	docker pull $(DOCKER_REGISTRY_EXTERNAL)docker-vegeta:latest
	docker pull $(DOCKERIO_REGISTRY)/athenz/k8s-athenz-sia:latest
	docker pull $(DOCKER_REGISTRY_EXTERNAL)k8s-athenz-sia:latest
	docker pull $(DOCKERIO_REGISTRY)/dexidp/dex:latest
	docker pull $(DOCKERIO_REGISTRY)/ealen/echo-server:latest
	docker pull $(DOCKERIO_REGISTRY)/envoyproxy/envoy:v1.34-latest
	docker pull $(DOCKERIO_REGISTRY)/hashicorp/vault:latest
	docker pull $(DOCKERIO_REGISTRY)/ghostunnel/ghostunnel:latest
	docker pull $(DOCKERIO_REGISTRY)/cfssl/cfssl:latest
	docker pull $(AGENTGATEWAY_REGISTRY)/agentgateway:latest
	docker pull $(DOCKERIO_REGISTRY)/mcp/playwright:latest
	docker pull $(DOCKERIO_REGISTRY)/openpolicyagent/kube-mgmt:latest
	docker pull $(DOCKERIO_REGISTRY)/openpolicyagent/opa:latest-envoy-static
	docker pull $(DOCKERIO_REGISTRY)/openpolicyagent/opa:0.66.0-static
	docker pull $(DOCKERIO_REGISTRY)/portainer/kubectl-shell:latest
	if [ "$$(uname -m)" = "aarch64" -o "$$(uname -m)" = "arm64" ]; then \
		docker pull $(DOCKERIO_REGISTRY)/tatyano/authorization-proxy:latest; \
	else \
		docker pull $(DOCKERIO_REGISTRY)/athenz/authorization-proxy:latest; \
	fi
	docker pull $(QUAYIO_REGISTRY)/keycloak/keycloak:latest
	docker pull $(DOCKERIO_REGISTRY)/library/postgres:alpine
	docker pull $(DOCKERIO_REGISTRY)/rustfs/rustfs:latest
	docker pull $(DOCKERIO_REGISTRY)/amazon/aws-cli:latest

deploy-kubernetes-in-docker:
	@DOCKER_REGISTRY=$(DOCKER_REGISTRY) $(MAKE) -C kubernetes kind-setup

load-kubernetes-images: install-kustomize
	@DOCKER_REGISTRY=$(DOCKER_REGISTRY) $(MAKE) -C kubernetes kind-load-images

load-kubernetes-images-internal: install-kustomize
	@DOCKER_REGISTRY=$(DOCKER_REGISTRY) $(MAKE) -C kubernetes kind-load-images-internal

load-kubernetes-images-external: install-kustomize
	@DOCKER_REGISTRY=$(DOCKER_REGISTRY) $(MAKE) -C kubernetes kind-load-images-external

load-kubernetes-images-thirdparty: install-kustomize
	@DOCKER_REGISTRY=$(DOCKER_REGISTRY) $(MAKE) -C kubernetes kind-load-images-thirdparty

set-kubernetes-athenz-build-env:
	@if [ -z "$${GITHUB_ENV:-}" ]; then exit 0; fi; \
set_env() { \
	[ -z "$$2" ] && return 0; \
	case "$$1" in \
		ATHENZ_IMAGE_TAG) pattern='^[A-Za-z0-9_][A-Za-z0-9_.-]{0,127}$$' ;; \
		TRACKING_GIT_REPO) pattern='^[A-Za-z0-9_.-]+/[A-Za-z0-9_.-]+$$' ;; \
		TRACKING_GIT_REF) pattern='^[A-Za-z0-9._/@+-]+$$' ;; \
		*) return 0 ;; \
	esac; \
	printf '%s' "$$2" | grep -Eq "$$pattern" || { echo "Invalid $$1: $$2" >&2; exit 1; }; \
	printf '%s=%s\n' "$$1" "$$2" >> "$$GITHUB_ENV"; \
	echo "$$1=$$2"; \
}; \
set_env ATHENZ_IMAGE_TAG "$${ATHENZ_IMAGE_TAG_INPUT:-}"; \
set_env TRACKING_GIT_REPO "$${TRACKING_GIT_REPO_INPUT:-}"; \
set_env TRACKING_GIT_REF "$${TRACKING_GIT_REF_INPUT:-}"; \
if [ "$${GITHUB_EVENT_NAME:-}" = "pull_request" ] && [ -n "$${GITHUB_EVENT_PATH:-}" ]; then \
	jq -r '.pull_request.body // ""' "$$GITHUB_EVENT_PATH" \
	| sed -n -E 's/^[[:space:]]*(ATHENZ_IMAGE_TAG|TRACKING_GIT_REPO|TRACKING_GIT_REF)[[:space:]]*=[[:space:]]*([^[:space:]`]+).*/\1=\2/p' \
	| while IFS='=' read -r key value; do set_env "$$key" "$$value"; done; \
fi

deploy-kubernetes-crypki-softhsm: generate-certificates
	@DOCKER_REGISTRY=$(DOCKER_REGISTRY) $(MAKE) -C kubernetes setup-crypki-softhsm deploy-crypki-softhsm

test-kubernetes-crypki-softhsm:
	@DOCKER_REGISTRY=$(DOCKER_REGISTRY) $(MAKE) -C kubernetes test-crypki-softhsm

use-kubernetes-crypki-softhsm: test-kubernetes-crypki-softhsm
	@DOCKER_REGISTRY=$(DOCKER_REGISTRY) $(MAKE) -C kubernetes switch-athenz-zts-cert-signer
	@DOCKER_REGISTRY=$(DOCKER_REGISTRY) $(MAKE) -C kubernetes setup-athenz-oauth2 deploy-athenz-oauth2

use-kubernetes-vault: test-kubernetes-vault-pki
	@DOCKER_REGISTRY=$(DOCKER_REGISTRY) $(MAKE) -C kubernetes switch-athenz-zts-cert-signer-vault
	@DOCKER_REGISTRY=$(DOCKER_REGISTRY) $(MAKE) -C kubernetes setup-athenz-oauth2 deploy-athenz-oauth2

deploy-kubernetes-rustfs:
	@DOCKER_REGISTRY=$(DOCKER_REGISTRY) $(MAKE) -C kubernetes setup-rustfs deploy-rustfs

test-kubernetes-rustfs:
	@DOCKER_REGISTRY=$(DOCKER_REGISTRY) $(MAKE) -C kubernetes test-rustfs

# ZMS Domain Syncer showcase (opt-in): reads signed domain data from ZMS and
# writes it to RustFS (S3-compatible). Deploying it does NOT change how ZTS
# reads domain data -- run `use-kubernetes-athenz-zms-syncer` to switch ZTS
# to read from RustFS instead of pulling from ZMS directly.
deploy-kubernetes-athenz-zms-syncer: generate-certificates
	@DOCKER_REGISTRY=$(DOCKER_REGISTRY) $(MAKE) -C kubernetes setup-athenz-zms-syncer deploy-athenz-zms-syncer

test-kubernetes-athenz-zms-syncer:
	@DOCKER_REGISTRY=$(DOCKER_REGISTRY) $(MAKE) -C kubernetes test-athenz-zms-syncer

show-kubernetes-athenz-zms-syncer-status:
	@DOCKER_REGISTRY=$(DOCKER_REGISTRY) $(MAKE) -C kubernetes show-athenz-zms-syncer-status

use-kubernetes-athenz-zms-syncer: test-kubernetes-athenz-zms-syncer
	@DOCKER_REGISTRY=$(DOCKER_REGISTRY) $(MAKE) -C kubernetes switch-athenz-zts-change-log-store

test-kubernetes-vault-pki:
	@DOCKER_REGISTRY=$(DOCKER_REGISTRY) $(MAKE) -C kubernetes test-vault-pki

deploy-kubernetes-athenz-oauth2: generate-certificates
	@DOCKER_REGISTRY=$(DOCKER_REGISTRY) $(MAKE) -C kubernetes setup-athenz-oauth2 deploy-athenz-oauth2
	@DOCKER_REGISTRY=$(DOCKER_REGISTRY) $(MAKE) -C kubernetes test-athenz-oauth2

test-kubernetes-athenz-oauth2:
	@DOCKER_REGISTRY=$(DOCKER_REGISTRY) $(MAKE) -C kubernetes test-athenz-oauth2

athenzusercert:
	@DOCKER_REGISTRY=$(DOCKER_REGISTRY) $(MAKE) -C kubernetes athenz-user-cert

deploy-kubernetes-vault:
	@DOCKER_REGISTRY=$(DOCKER_REGISTRY) $(MAKE) -C kubernetes setup-vault deploy-vault

check-kubernetes-vault:
	@DOCKER_REGISTRY=$(DOCKER_REGISTRY) $(MAKE) -C kubernetes test-vault

deploy-kubernetes-vault-userauth: generate-certificates deploy-kubernetes-vault
	@DOCKER_REGISTRY=$(DOCKER_REGISTRY) $(MAKE) -C kubernetes check-vault
	@DOCKER_REGISTRY=$(DOCKER_REGISTRY) $(MAKE) -C kubernetes test-vault-pki
	@DOCKER_REGISTRY=$(DOCKER_REGISTRY) $(MAKE) -C kubernetes switch-athenz-zts-cert-signer-vault
	@DOCKER_REGISTRY=$(DOCKER_REGISTRY) $(MAKE) -C kubernetes deploy-athenz
	@DOCKER_REGISTRY=$(DOCKER_REGISTRY) $(MAKE) -C kubernetes check-athenz test-athenz
	@DOCKER_REGISTRY=$(DOCKER_REGISTRY) $(MAKE) -C kubernetes setup-athenz-identityprovider deploy-athenz-identityprovider
	@DOCKER_REGISTRY=$(DOCKER_REGISTRY) $(MAKE) -C kubernetes setup-athenz-oauth2 deploy-athenz-oauth2

deploy-kubernetes-athenz: generate-certificates
	@DOCKER_REGISTRY=$(DOCKER_REGISTRY) $(MAKE) -C kubernetes deploy-athenz

deploy-kubernetes-athenz-identityprovider: install-parsers
	@DOCKER_REGISTRY=$(DOCKER_REGISTRY) $(MAKE) -C kubernetes setup-athenz-identityprovider deploy-athenz-identityprovider

test-kubernetes-athenz-identityprovider:
	@DOCKER_REGISTRY=$(DOCKER_REGISTRY) $(MAKE) -C kubernetes test-athenz-identityprovider

test-kubernetes-athenz-identityprovider-openpolicyagent:
	@DOCKER_REGISTRY=$(DOCKER_REGISTRY) $(MAKE) -C kubernetes test-athenz-identityprovider-openpolicyagent

test-kubernetes-athenz-identityprovider-openpolicyagent-coverage:
	@DOCKER_REGISTRY=$(DOCKER_REGISTRY) $(MAKE) -C kubernetes test-athenz-identityprovider-openpolicyagent-coverage

deploy-kubernetes-athenz-authorizer:
	@DOCKER_REGISTRY=$(DOCKER_REGISTRY) $(MAKE) -C kubernetes setup-athenz-authorizer deploy-athenz-authorizer

test-kubernetes-athenz-authorizer:
	@DOCKER_REGISTRY=$(DOCKER_REGISTRY) $(MAKE) -C kubernetes test-athenz-authorizer

deploy-kubernetes-athenz-authzenvoy:
	@DOCKER_REGISTRY=$(DOCKER_REGISTRY) $(MAKE) -C kubernetes setup-athenz-authzenvoy deploy-athenz-authzenvoy

test-kubernetes-athenz-authzenvoy:
	@DOCKER_REGISTRY=$(DOCKER_REGISTRY) $(MAKE) -C kubernetes test-athenz-authzenvoy

deploy-kubernetes-athenz-authzwebhook:
	@DOCKER_REGISTRY=$(DOCKER_REGISTRY) $(MAKE) -C kubernetes setup-athenz-authzwebhook deploy-athenz-authzwebhook

test-kubernetes-athenz-authzwebhook:
	@DOCKER_REGISTRY=$(DOCKER_REGISTRY) $(MAKE) -C kubernetes test-athenz-authzwebhook

deploy-kubernetes-athenz-authzproxy:
	@DOCKER_REGISTRY=$(DOCKER_REGISTRY) $(MAKE) -C kubernetes setup-athenz-authzproxy deploy-athenz-authzproxy

test-kubernetes-athenz-authzproxy:
	@DOCKER_REGISTRY=$(DOCKER_REGISTRY) $(MAKE) -C kubernetes test-athenz-authzproxy

deploy-kubernetes-athenz-client:
	@DOCKER_REGISTRY=$(DOCKER_REGISTRY) $(MAKE) -C kubernetes setup-athenz-client deploy-athenz-client

test-kubernetes-athenz-client:
	@DOCKER_REGISTRY=$(DOCKER_REGISTRY) $(MAKE) -C kubernetes test-athenz-client

deploy-kubernetes-athenz-workloads:
	@DOCKER_REGISTRY=$(DOCKER_REGISTRY) $(MAKE) -C kubernetes setup-athenz-workloads deploy-athenz-workloads

test-kubernetes-athenz-workloads:
	@DOCKER_REGISTRY=$(DOCKER_REGISTRY) $(MAKE) -C kubernetes test-athenz-workloads

deploy-kubernetes-athenz-grpc-authorizer:
	@$(MAKE) -C kubernetes setup-athenz-grpc-authorizer

test-kubernetes-athenz-grpc-authorizer:
	@$(MAKE) -C kubernetes test-athenz-grpc-authorizer

.PHONY: deploy-kubernetes-athenz-agentgateway test-kubernetes-athenz-agentgateway demo-kubernetes-athenz-agentgateway-opencode
deploy-kubernetes-athenz-agentgateway:
	@$(MAKE) -C kubernetes/agentgateway deploy

test-kubernetes-athenz-agentgateway:
	@$(MAKE) -C kubernetes/agentgateway test

demo-kubernetes-athenz-agentgateway-opencode:
	@$(MAKE) -C kubernetes/agentgateway opencode

deploy-kubernetes-athenz-loadtest:
	@DOCKER_REGISTRY=$(DOCKER_REGISTRY) $(MAKE) -C kubernetes deploy-athenz-loadtest

test-kubernetes-athenz-envoy-loadtest:
	@DOCKER_REGISTRY=$(DOCKER_REGISTRY) $(MAKE) -C kubernetes test-athenz-envoy-loadtest

test-kubernetes-athenz-grpc-authorizer-loadtest:
	@$(MAKE) -C kubernetes test-athenz-grpc-authorizer-loadtest

report-kubernetes-athenz-grpc-authorizer-loadtest:
	@$(MAKE) -C kubernetes report-athenz-grpc-authorizer-loadtest

test-kubernetes-athenz-loadtest:
	@DOCKER_REGISTRY=$(DOCKER_REGISTRY) $(MAKE) -C kubernetes test-athenz-loadtest

report-kubernetes-athenz-loadtest:
	@DOCKER_REGISTRY=$(DOCKER_REGISTRY) $(MAKE) -C kubernetes report-athenz-loadtest

test-kubernetes-athenz-envoy2envoyextauthz:
	@DOCKER_REGISTRY=$(DOCKER_REGISTRY) $(MAKE) -C kubernetes test-athenz-envoy2envoyextauthz

test-kubernetes-athenz-envoy2envoyfilter:
	@DOCKER_REGISTRY=$(DOCKER_REGISTRY) $(MAKE) -C kubernetes test-athenz-envoy2envoyfilter

test-kubernetes-athenz-envoy2envoywebhook:
	@DOCKER_REGISTRY=$(DOCKER_REGISTRY) $(MAKE) -C kubernetes test-athenz-envoy2envoywebhook

test-kubernetes-athenz-envoy2authzproxy:
	@DOCKER_REGISTRY=$(DOCKER_REGISTRY) $(MAKE) -C kubernetes test-athenz-envoy2authzproxy

test-kubernetes-athenz-envoy2grpc-authorizer:
	@$(MAKE) -C kubernetes test-athenz-envoy2grpc-authorizer

test-kubernetes-athenz-showcases:
	@DOCKER_REGISTRY=$(DOCKER_REGISTRY) $(MAKE) -C kubernetes test-athenz-showcases

test-kubernetes-athenz-solution-template-reload: install-parsers
	@DOCKER_REGISTRY=$(DOCKER_REGISTRY) $(MAKE) -C kubernetes test-athenz-solution-template-reload

check-kubernetes-athenz: install-parsers
	@DOCKER_REGISTRY=$(DOCKER_REGISTRY) $(MAKE) -C kubernetes check-athenz

test-kubernetes-athenz: install-parsers
	@DOCKER_REGISTRY=$(DOCKER_REGISTRY) $(MAKE) -C kubernetes test-athenz

clean-docker-athenz: clean-certificates
	@VERSION=$(VERSION) $(MAKE) -C docker clean-athenz

build-deploy-docker-athenz: build-java generate-certificates
	@VERSION=$(VERSION) $(MAKE) -C docker build-deploy-athenz

deploy-docker-athenz: generate-certificates
	@VERSION=$(VERSION) $(MAKE) -C docker deploy-athenz

check-docker-athenz: install-parsers
	@$(MAKE) -C docker check-athenz

test-docker-athenz: install-parsers
	@$(MAKE) -C docker test-athenz
