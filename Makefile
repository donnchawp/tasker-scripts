# Runs a target in every project folder that has its own Makefile.
PROJECTS := $(dir $(wildcard */Makefile))

.PHONY: help test lint

help: ## Show targets
	@grep -E '^[a-z ]+:.*##' $(MAKEFILE_LIST) | awk -F':.*## ' '{printf "  %-10s %s\n", $$1, $$2}'
	@echo "  Projects: $(PROJECTS)"

test lint: ## Run test or lint in every project
	@for p in $(PROJECTS); do echo "== $$p"; $(MAKE) --no-print-directory -C $$p $@ || exit 1; done
