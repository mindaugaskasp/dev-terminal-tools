# Make targets over install.sh. Tool names come from the files in tools/.
# Run make (or make help) for the targets, make help <tool> for one tool.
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

# For help, install, update, check-outdated and uninstall, the words after the target are
# tool names, not targets: turn them into arguments for the scripts
# and give make an empty rule for each so it doesn't try to build them.
ARG_TARGETS := help install update check-outdated uninstall keys db review
ifneq ($(filter $(firstword $(MAKECMDGOALS)),$(ARG_TARGETS)),)
  TOOL_ARGS := $(wordlist 2,$(words $(MAKECMDGOALS)),$(MAKECMDGOALS))
  $(eval $(TOOL_ARGS):;@:)
endif
comma := ,
empty :=
space := $(empty) $(empty)
ONLY := $(if $(TOOL_ARGS),--only $(subst $(space),$(comma),$(strip $(TOOL_ARGS))))

# Every script in the project, for make check.
SH_SCRIPTS := install.sh uninstall.sh lib/*.sh lib/pm/*.sh tools/*.sh test/*.sh \
  bin/rex-review bin/db bin/keys macos/rex-hotkey-debug
PY_SCRIPTS := bin/dbeaver-to-harlequin

.DEFAULT_GOAL := help
.PHONY: help keys db dbeaver-to-harlequin review rex-toggle rex-hotkey-debug install install-all check-outdated update uninstall uninstall-all list dry-run check test-linux test-uninstall-linux

##@ Help

help: ## Show this help; make help <tool> shows one tool
ifeq ($(TOOL_ARGS),)
	@b=; c=; r=; if [ -t 1 ]; then b=$$'\033[1m' c=$$'\033[36m' r=$$'\033[0m'; fi; \
	awk -v b="$$b" -v c="$$c" -v r="$$r" 'BEGIN { FS = ":.*## " } \
	  /^##@ / { printf "\n%s%s%s\n", b, substr($$0, 5), r; next } \
	  /^[a-z%-]+:.*## / { t = $$1; sub(/%/, "<tool>", t); printf "  %s%-22s%s %s\n", c, t, r, $$2 }' $(MAKEFILE_LIST); \
	printf '\n%sOptions%s\n' "$$b" "$$r"; \
	echo "  YES=1                  answer yes to every question"; \
	echo "  DRY=1                  print the commands without running them"; \
	echo "  BREW=1                 on Linux, use Homebrew instead of the system package manager"; \
	printf '\n%sExamples%s\n' "$$b" "$$r"; \
	echo "  make install yazi k9s          install two tools"; \
	echo "  make install-all YES=1         install everything missing, no questions"; \
	echo "  make check-outdated            see what has a newer version"; \
	echo "  make uninstall bat DRY=1       show what removing bat would run"; \
	echo "  make help yazi                 what yazi is and how it installs here"; \
	printf '\n%sTools%s\n' "$$b" "$$r"
	@./install.sh --list
else
	@for t in $(TOOL_ARGS); do ./install.sh --info $$t || exit 1; echo; done
endif

##@ Install

install: ## Choose tools from a menu; or: make install <tool>...
	./install.sh $(ONLY) $(FLAGS)

install-all: ## Install every missing tool
	./install.sh --all $(FLAGS)

##@ Update

check-outdated: ## Check for newer versions; or: make check-outdated <tool>...
	@./install.sh --outdated $(ONLY)

update: ## Upgrade tools with a newer version; or: make update <tool>...
	./install.sh --update $(ONLY) $(FLAGS)

##@ Uninstall

uninstall: ## Choose tools to remove from a menu; or: make uninstall <tool>...
	./uninstall.sh $(UFLAGS) $(TOOL_ARGS)

uninstall-all: ## Remove every installed tool
	./uninstall.sh --all $(UFLAGS)

uninstall-%: ## Remove one tool, e.g. make uninstall-rex-review-agent-skill
	./uninstall.sh $(UFLAGS) $*

##@ Shortcuts

# Guarded so `make keys db` (db as keys' argument) doesn't redefine db.
ifeq ($(filter keys,$(TOOL_ARGS)),)
keys: ## Print every shortcut and command set up here; or: make keys rex|yazi|review|db
	@bin/keys $(TOOL_ARGS)
endif

ifeq ($(filter db,$(TOOL_ARGS)),)
db: ## Open a saved harlequin connection (pick one); or: make db <name>, make db list
	@bin/db $(if $(filter list,$(TOOL_ARGS)),-l,$(TOOL_ARGS))
endif

dbeaver-to-harlequin: ## Copy DBeaver's connections into ~/.harlequin.toml (DRY=1 previews, PASSWORDS=1 copies passwords)
	@bin/dbeaver-to-harlequin $(if $(filter 1,$(DRY)),--dry-run) $(if $(filter 1,$(PASSWORDS)),--passwords)

##@ Rex

ifeq ($(filter review,$(TOOL_ARGS)),)   # `make keys review` prints the review keys instead
review: ## Open a review tab (tuicr) for this repo; or: make review <dir> (FOCUS=0 keeps this tab in front)
	@bin/rex-review open $(if $(filter 0,$(FOCUS)),--no-focus) "$(or $(TOOL_ARGS),$(CURDIR))"
endif

rex-toggle: ## Show or hide Rex once, like the Ctrl+` hotkey (macOS)
	@command -v rex-hotkey >/dev/null || { echo "rex-hotkey isn't installed: make install rex-hotkey"; exit 1; }
	@rex-hotkey --toggle

rex-hotkey-debug: ## Log each hotkey press, to find which key works; Ctrl+C stops (macOS)
	@macos/rex-hotkey-debug

##@ Info

ifeq ($(filter list,$(TOOL_ARGS)),)   # `make db list` lists connections instead
list: ## List tools and whether they're installed
	@./install.sh --list
endif

dry-run: ## Show what 'make install-all' would run
	./install.sh --all --dry-run

##@ Development

check: ## Syntax-check every script (and shellcheck, if installed)
	@for f in $(SH_SCRIPTS); do bash -n "$$f" || exit 1; done
	@if command -v python3 >/dev/null; then \
	  for f in $(PY_SCRIPTS); do python3 -c 'import ast,sys; ast.parse(open(sys.argv[1]).read(), sys.argv[1])' "$$f" || exit 1; done; fi
	@if command -v shellcheck >/dev/null; then \
	  shellcheck -x -s bash -e SC1090,SC1091,SC2034 $(SH_SCRIPTS); \
	else echo "shellcheck not installed; ran bash -n only"; fi
	@if command -v xcrun >/dev/null && xcrun --find swiftc >/dev/null 2>&1; then \
	  for f in macos/*.swift; do xcrun swiftc -swift-version 5 -typecheck "$$f" || exit 1; done; fi
	@echo "check passed"

test-linux: ## Install, update and uninstall everything in Docker (DISTROS=...)
	@for d in $(DISTROS); do \
	  echo "=== $$d"; \
	  docker run --rm -v "$(CURDIR):/repo:ro" "$$d" bash /repo/test/in-container.sh || { echo "FAILED on $$d"; exit 1; }; \
	done; echo "test-linux passed"

test-uninstall-linux: ## Uninstall tool by tool in Docker and check what's left
	@for d in $(DISTROS); do \
	  echo "=== $$d"; \
	  docker run --rm -v "$(CURDIR):/repo:ro" "$$d" bash /repo/test/uninstall-in-container.sh || { echo "FAILED on $$d"; exit 1; }; \
	done; echo "test-uninstall-linux passed"
