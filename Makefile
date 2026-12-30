SCRIPTS_DIR := ./scripts

.PHONY: build publish test test-server test-desktop

build:
	@$(SCRIPTS_DIR)/build.sh

publish: build
	@$(SCRIPTS_DIR)/publish.sh

test:
	@$(SCRIPTS_DIR)/test.sh

test-server:
	@$(SCRIPTS_DIR)/test.sh server

test-desktop:
	@$(SCRIPTS_DIR)/test.sh desktop
