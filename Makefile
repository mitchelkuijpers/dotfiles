PROFILE ?= mitkuijp
FLAKE ?= .#$(PROFILE)
BACKUP_EXT ?= backup
SANDBOX_WORKSPACE ?= .

.DEFAULT_GOAL := help

.PHONY: help switch build check show update fmt lint unlock lock export-key import-key vm vm-new vm-check sandbox-build sandbox-run

help:
	@echo "Available targets:"
	@echo "  make switch  - Apply Home Manager config ($(FLAKE)) with *.$(BACKUP_EXT) backups"
	@echo "  make build   - Build activation package"
	@echo "  make sandbox-build - Build and validate the local Docker Sandbox kits"
	@echo "  make sandbox-run   - Start a Docker Sandbox using the last built kits (SANDBOX_WORKSPACE=.)"
	@echo "  make check   - Run flake checks"
	@echo "  make fmt     - Format Nix files with alejandra"
	@echo "  make lint    - Run static Nix linters (statix + deadnix)"
	@echo "  make show    - Show flake outputs"
	@echo "  make update  - Update flake.lock"
	@echo "  make vm VM=<ssh-dest> [CFG=<flake-config>] - Bootstrap/update an agent VM (plans/agent-vms.md)"
	@echo "  make vm-new VM=<name> REV=<commit> - Create and verify an exe.dev agent VM"
	@echo "  make vm-check VM=<name> REV=<commit> - Verify an existing exe.dev agent VM"
	@echo "  make unlock  - Decrypt secrets with git-crypt"
	@echo "  make lock    - Re-encrypt secrets (git-crypt lock)"
	@echo "  make export-key - Export git-crypt key as base64 for backup"
	@echo "  make import-key - Restore git-crypt key from base64 backup"

switch:
	nix run . -- switch --flake $(FLAKE) -b $(BACKUP_EXT)

build:
	nix build .#homeConfigurations.$(PROFILE).activationPackage

sandbox-build:
	@set -eu; \
	data_dir="$${XDG_DATA_HOME:-$$HOME/.local/share}/dotfiles"; \
	mkdir -p "$$data_dir"; \
	kits="$$data_dir/docker-sandbox-kit"; \
	nix build .#docker-sandbox-kit --out-link "$$kits"; \
	kits=$$(cd -- "$$kits" && pwd -P); \
	sbx kit validate "$$kits/extensible-shell"; \
	sbx kit validate "$$kits/home-shell" --kit-arg home-shell.auto_start=true

sandbox-run: export SANDBOX_WORKSPACE := $(SANDBOX_WORKSPACE)
sandbox-run:
	bash sandboxes/docker/run.sh --terminal -- "$$SANDBOX_WORKSPACE"

check:
	nix flake check

fmt:
	nix fmt .

lint:
	nix run nixpkgs#statix -- check .
	nix run nixpkgs#deadnix -- .

show:
	nix flake show

update:
	nix flake update

vm:
	@test -n "$(VM)" || { echo "usage: make vm VM=<ssh-dest> [CFG=<flake-config>]"; echo "  e.g. make vm VM=my-vm.exe.xyz"; echo "       make vm VM=mybox@shellbox.dev CFG=shellbox"; exit 1; }
	./scripts/bootstrap-vm.sh $(VM) $(CFG)

vm-new vm-check: export VM := $(VM)
vm-new vm-check: export REV := $(REV)
vm-new:
	bash scripts/new-exedev-vm.sh

vm-check:
	bash scripts/new-exedev-vm.sh --check

unlock:
	git-crypt unlock

lock:
	git-crypt lock

export-key:
	git-crypt export-key /tmp/git-crypt-key-backup
	base64 /tmp/git-crypt-key-backup > git-crypt-key-backup.b64
	@rm /tmp/git-crypt-key-backup
	@echo "Key exported to git-crypt-key-backup.b64 — store this in Bitwarden"

import-key:
	base64 -d git-crypt-key-backup.b64 > /tmp/git-crypt-key-backup
	git-crypt unlock /tmp/git-crypt-key-backup
	@rm /tmp/git-crypt-key-backup
