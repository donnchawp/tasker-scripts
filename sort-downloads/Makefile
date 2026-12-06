.PHONY: help test lint

help: ## Show targets
	@grep -E '^[a-z]+:.*##' $(MAKEFILE_LIST) | awk -F':.*## ' '{printf "  %-8s %s\n", $$1, $$2}'

test: ## Run behaviour tests under dash (close to Android's mksh)
	@sh test/sort-downloads.test.sh

lint: ## Shellcheck the script and tests
	@shellcheck -s sh sort-downloads.sh test/sort-downloads.test.sh
