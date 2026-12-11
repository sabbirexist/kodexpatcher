.DEFAULT_GOAL := help
.PHONY: help build lint test keystore options apkeep apkmd clean

help: ## Show this help
	@grep -E '^[a-z-]+:.*## ' $(MAKEFILE_LIST) | awk -F':.*## ' '{printf "  %-10s %s\n", $$1, $$2}'

build: ## Patch all enabled apps into dist/ (APP=youtube to build one)
	bash scripts/build.sh $(APP)

lint: ## Validate config and run ShellCheck
	python3 scripts/config.py --file config/apps.json validate
	shellcheck -x -S warning scripts/*.sh tests/smoke.sh tests/stubs/*

test: ## Run the stubbed smoke tests (no network needed)
	bash tests/smoke.sh

keystore: ## Create the signing key and upload it as Actions secrets
	bash scripts/gen-keystore.sh --upload

options: ## Generate a Morphe options file: make options APP=youtube
	@test -n "$(APP)" || (echo "usage: make options APP=<app-id>" && exit 1)
	bash scripts/options-create.sh $(APP)

apkeep: ## Install apkeep, used to fetch stock APKs
	bash scripts/install-apkeep.sh

apkmd: ## Install apkmd, used to fetch stock APKs from APKMirror
	bash scripts/install-apkmd.sh

clean: ## Remove build output and downloaded tools
	rm -rf .work dist
