# Make targets over install.sh. Tool names come from the files in tools/.
#
#   make install                 choose tools from a menu
#   make install yazi k9s        install these tools
#   make install-all             install every missing tool
#   make check-outdated [tool...]  check for newer versions; changes nothing
#   make update [tool...]        upgrade tools that have a newer version
#   make uninstall [tool...]     remove tools (a menu without tool names)
#   make uninstall-all           remove every installed tool
#   make uninstall-<tool>        remove one tool, e.g. make uninstall-rex-review-agent-skill
#
# Options: YES=1 answers yes to every question, DRY=1 prints commands only,
# BREW=1 uses Homebrew on Linux. e.g. make install-all YES=1

SHELL := /bin/bash
UFLAGS := $(if $(filter 1,$(YES)),--yes) $(if $(filter 1,$(DRY)),--dry-run)
FLAGS := $(if $(filter 1,$(YES)),--yes) $(if $(filter 1,$(DRY)),--dry-run) $(if $(filter 1,$(BREW)),--brew)
DISTROS ?= ubuntu:24.04 fedora:41 opensuse/tumbleweed

# For install, update, check-outdated and uninstall, the words after the target are
# tool names, not targets: turn them into arguments for the scripts
# and give make an empty rule for each so it doesn't try to build them.
ARG_TARGETS := install update check-outdated uninstall
ifneq ($(filter $(firstword $(MAKECMDGOALS)),$(ARG_TARGETS)),)
  TOOL_ARGS := $(wordlist 2,$(words $(MAKECMDGOALS)),$(MAKECMDGOALS))
  $(eval $(TOOL_ARGS):;@:)
endif
comma := ,
empty :=
space := $(empty) $(empty)
ONLY := $(if $(TOOL_ARGS),--only $(subst $(space),$(comma),$(strip $(TOOL_ARGS))))

.DEFAULT_GOAL := help
.PHONY: help install install-all check-outdated update uninstall uninstall-all list dry-run check test-linux test-uninstall-linux

help: ## Show targets and tools
	@echo "Targets:"
	@grep -E '^[a-z%-]+:.*## ' $(MAKEFILE_LIST) | sed -E -e 's/:.*## /	/' -e 's/%/<tool>/' | awk -F'\t' '{printf "  %-22s %s\n", $$1, $$2}'
	@echo
	@echo "Options: YES=1 (yes to all questions), DRY=1 (print only), BREW=1 (Homebrew on Linux)"
	@echo
	@./install.sh --list

install: ## Choose tools from a menu; or: make install <tool>...
	./install.sh $(ONLY) $(FLAGS)

install-all: ## Install every missing tool
	./install.sh --all $(FLAGS)

check-outdated: ## Check for newer versions; or: make check-outdated <tool>...
	@./install.sh --outdated $(ONLY)

update: ## Upgrade tools with a newer version; or: make update <tool>...
	./install.sh --update $(ONLY) $(FLAGS)

uninstall: ## Choose tools to remove from a menu; or: make uninstall <tool>...
	./uninstall.sh $(UFLAGS) $(TOOL_ARGS)

uninstall-all: ## Remove every installed tool
	./uninstall.sh --all $(UFLAGS)

uninstall-%: ## Remove one tool, e.g. make uninstall-rex-review-agent-skill
	./uninstall.sh $(UFLAGS) $*

list: ## List tools and whether they're installed
	@./install.sh --list

dry-run: ## Show what 'make install-all' would run
	./install.sh --all --dry-run

check: ## Syntax-check every script (and shellcheck, if installed)
	@for f in install.sh uninstall.sh lib/*.sh tools/*.sh bin/rex-review; do bash -n "$$f" || exit 1; done
	@if command -v shellcheck >/dev/null; then \
	  shellcheck -x -s bash -e SC1090,SC1091,SC2034 install.sh uninstall.sh lib/*.sh tools/*.sh bin/rex-review; \
	else echo "shellcheck not installed; ran bash -n only"; fi
	@echo "check passed"

test-linux: ## Install, update and uninstall everything in Docker (DISTROS="ubuntu:24.04 fedora:41 opensuse/tumbleweed")
	@for d in $(DISTROS); do \
	  echo "=== $$d"; \
	  docker run --rm -v "$(CURDIR):/repo:ro" "$$d" bash /repo/test/in-container.sh || { echo "FAILED on $$d"; exit 1; }; \
	done; echo "test-linux passed"

test-uninstall-linux: ## Uninstall tool by tool in Docker and check what's left (DISTROS=...)
	@for d in $(DISTROS); do \
	  echo "=== $$d"; \
	  docker run --rm -v "$(CURDIR):/repo:ro" "$$d" bash /repo/test/uninstall-in-container.sh || { echo "FAILED on $$d"; exit 1; }; \
	done; echo "test-uninstall-linux passed"
