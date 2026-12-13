# Make targets over install.sh. The tool targets come from the files in
# tools/, so adding a tool file adds its target here too.
#
#   make help              this list
#   make <tool>            install one tool, e.g. make yazi
#   make uninstall-<tool>  run a tool's uninstall step, e.g. make uninstall-rex-review
#
# Options: YES=1 answers yes to every question, DRY=1 prints commands only,
# BREW=1 uses Homebrew on Linux. e.g. make all YES=1, make k9s DRY=1

SHELL := /bin/bash
TOOLS := $(shell ./install.sh --ids)
FLAGS := $(if $(filter 1,$(YES)),--yes) $(if $(filter 1,$(DRY)),--dry-run) $(if $(filter 1,$(BREW)),--brew)
DISTROS ?= ubuntu:24.04 fedora:41

.DEFAULT_GOAL := help
.PHONY: help install all list dry-run check test-linux $(TOOLS)

help: ## Show targets and tools
	@echo "Targets:"
	@grep -E '^[a-z-]+:.*## ' $(MAKEFILE_LIST) | sed -E 's/:.*## /\t/' | awk -F'\t' '{printf "  %-20s %s\n", $$1, $$2}'
	@echo "  <tool>               Install one tool (see below)"
	@echo "  uninstall-<tool>     Run a tool's uninstall step"
	@echo
	@echo "Options: YES=1 (yes to all questions), DRY=1 (print only), BREW=1 (Homebrew on Linux)"
	@echo
	@./install.sh --list

install: ## Choose tools from a menu
	./install.sh $(FLAGS)

all: ## Install every missing tool
	./install.sh --all $(FLAGS)

list: ## List tools and whether they're installed
	@./install.sh --list

dry-run: ## Show what 'make all' would run
	./install.sh --all --dry-run

$(TOOLS):
	./install.sh --only $@ $(FLAGS)

uninstall-%:
	./install.sh --uninstall $* $(FLAGS)

check: ## Syntax-check every script (and shellcheck, if installed)
	@for f in install.sh lib/*.sh tools/*.sh bin/rex-review; do bash -n "$$f" || exit 1; done
	@if command -v shellcheck >/dev/null; then \
	  shellcheck -x -s bash -e SC1090,SC1091,SC2034 install.sh lib/*.sh tools/*.sh bin/rex-review; \
	else echo "shellcheck not installed; ran bash -n only"; fi
	@echo "check passed"

test-linux: ## Install everything twice in Docker (DISTROS="ubuntu:24.04 fedora:41")
	@for d in $(DISTROS); do \
	  echo "=== $$d"; \
	  docker run --rm -v "$(CURDIR):/repo:ro" "$$d" bash -c ' \
	    if command -v apt-get >/dev/null; then apt-get update -qq && apt-get install -y -qq curl ca-certificates git >/dev/null; \
	    elif command -v dnf >/dev/null; then dnf install -y -q git >/dev/null; \
	    elif command -v pacman >/dev/null; then sed -i "/^\[options\]/a DisableSandbox" /etc/pacman.conf; fi; \
	    /repo/install.sh --yes >/tmp/first.log 2>&1; first=$$?; \
	    grep -E "installed:|failed:" /tmp/first.log; \
	    second=$$(/repo/install.sh --yes 2>&1 | tail -1); echo "second run: $$second"; \
	    [ $$first = 0 ] && [ "$$second" = "Nothing to install: every tool is already installed." ] \
	  ' || { echo "FAILED on $$d"; exit 1; }; \
	done; echo "test-linux passed"
