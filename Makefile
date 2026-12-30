SCRIPTS_DIR := ./scripts

.PHONY: build publish test test-full test-min

build:
	@$(SCRIPTS_DIR)/build.sh

publish: build
	@$(SCRIPTS_DIR)/publish.sh

test:
	@$(SCRIPTS_DIR)/test.sh

test-full:
	@$(SCRIPTS_DIR)/test.sh full

test-min:
	@$(SCRIPTS_DIR)/test.sh min
