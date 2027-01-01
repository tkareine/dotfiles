CLEAN_FILES := $(foreach file,GPATH GRTAGS GTAGS TAGS,test/fixture/gtags/$(file))

INSTALL_ARGS :=

SHFMT_OPTS := --diff
SHFMT_DOCKER_IMAGE := mvdan/shfmt:v3-alpine

export SHELLCHECK_OPTS := -s bash -e SC1090
SHELLCHECK_CONTAINER_IMAGE := koalaman/shellcheck:stable

RUBOCOP_CONFIG_FILE := .config/rubocop/config.yml
RUBOCOP_CONTAINER_IMAGE := ruby:4

TEST_RUNNER := test/support/runner.sh
TEST_FILES := $(wildcard test/*-test.sh)
TEST_BASH_FILES := $(wildcard test/bash*-test.sh)
TEST_BASH_CONTAINER_IMAGES := bash!5 bash!4.4
TEST_DEBIAN_FILES := test/bash-test.sh test/gtags-test.sh test/yaml2json-test.sh
TEST_DEBIAN_CONTAINER_IMAGE := debian!13

.PHONY: help
help: SHELL := bash
help:
	@echo -e "$(subst $(newline),\n,$(help_text))"

.PHONY: install
install:
	./install.sh $(INSTALL_ARGS)

.PHONY: clean
clean:
	rm -f $(CLEAN_FILES)

.PHONY: lint
lint: shfmt shellcheck rubocop

.PHONY: lint-docker
lint-docker: shfmt-docker shellcheck-docker rubocop-docker

.PHONY: shfmt
shfmt: SHELL := bash
shfmt:
	shfmt $(SHFMT_OPTS) $$(< .sh-files)

.PHONY: shfmt-docker
shfmt-docker: SHELL := bash
shfmt-docker:
	docker run \
	    --rm \
	    --volume "$(CURDIR):/work:ro" \
	    --workdir /work \
	    "$(SHFMT_DOCKER_IMAGE)" $(SHFMT_OPTS) \
	    $$(< .sh-files)

.PHONY: shellcheck
shellcheck: SHELL := bash
shellcheck:
	shellcheck $$(< .sh-files)

.PHONY: shellcheck-docker
shellcheck-docker: SHELL := bash
shellcheck-docker:
	docker run \
	    --rm \
	    --env SHELLCHECK_OPTS="$(SHELLCHECK_OPTS)" \
	    --volume "$(CURDIR):/work:ro" \
	    --workdir /work \
	    "$(SHELLCHECK_CONTAINER_IMAGE)" \
	    $$(< .sh-files)

.PHONY: rubocop
rubocop: SHELL := bash
rubocop:
	rubocop --config "$(CURDIR)/$(RUBOCOP_CONFIG_FILE)" $$(< .rubocop-files)

.PHONY: rubocop-docker
rubocop-docker:
	docker run \
	    --rm \
	    --volume "$(CURDIR):/work:ro" \
	    --workdir /work \
	    "$(RUBOCOP_CONTAINER_IMAGE)" \
	    sh -c "$(subst $(newline),; ,$(test_rubocop_container_cmds))"

.PHONY: test
test:
	"$(TEST_RUNNER)" $(TEST_FILES)

.PHONY: test-docker
test-docker: test-bash-docker test-debian-docker

.PHONY: test-bash-docker
test-bash-docker: $(TEST_BASH_CONTAINER_IMAGES)

.PHONY: $(TEST_BASH_CONTAINER_IMAGES)
$(TEST_BASH_CONTAINER_IMAGES):
	docker run \
	    --rm \
	    --tty \
	    --env SHELL=/usr/local/bin/bash \
	    --volume "$(CURDIR):/work:ro" \
	    --workdir /work \
	    "$(subst !,:,$@)" \
	    bash -c "$(subst $(newline),; ,$(test_bash_docker_cmds))"

.PHONY: test-debian-docker
test-debian-docker:
	docker run \
	    --rm \
	    --tty \
	    --env SHELL=/bin/bash \
	    --volume "$(CURDIR):/work:ro" \
	    --volume "$(CURDIR)/test/fixture:/work/test/fixture" \
	    --workdir /work \
	    "$(subst !,:,$(TEST_DEBIAN_CONTAINER_IMAGE))" \
	    bash -c "$(subst $(newline),; ,$(test_debian_docker_cmds))"

define newline


endef

define test_rubocop_container_cmds
set -x
gem install rubocop
rubocop --config /work/$(RUBOCOP_CONFIG_FILE) $$(tr '\n' ' ' < .rubocop-files)
endef

define test_bash_docker_cmds
set -x
./install.sh -f $(INSTALL_ARGS)
$(TEST_RUNNER) $(TEST_BASH_FILES)
endef

define test_debian_docker_cmds
set -x
apt update
apt install --yes --no-install-recommends --quiet make universal-ctags python-is-python3 python3-pygments global ruby
./install.sh -f $(INSTALL_ARGS)
bash --login -c '$(TEST_RUNNER) $(TEST_DEBIAN_FILES)'
endef

define help_text
Targets:

  help                    Show this guide

  clean                   Remove test artifacts

  install                 Install dotfiles; for more options, see \`make install INSTALL_ARGS=-h\`

  lint                    Run linters on source files
  lint-docker             Run linters on source files in a Docker container
  shfmt                   Run shfmt on source files
  shfmt-docker            Run shfmt on source files in a Docker container
  shellcheck              Run ShellCheck on source files
  shellcheck-docker       Run ShellCheck on source files in a Docker container
  rubocop                 Run RuboCop on source files
  rubocop-docker          Run RuboCop on source files in a Docker container

  test                    Run tests (requires install) (select: TEST_FILES=test/*-test.sh)
  test-docker             Run tests in Docker containers
  test-bash-docker        Run Bash specific tests in Docker containers
  test-debian-docker      Run tests requiring complex dependencies in a Docker container
endef
