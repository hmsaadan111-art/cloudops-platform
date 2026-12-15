# Common tasks. Run `make help` for the list.
ENV ?= dev
IMAGE ?= cloudops-api:local

.PHONY: help test build run up down lint tf-init tf-plan tf-apply addons deploy rollback smoke ansible-check ansible

help: ## Show this help
	@grep -E '^[a-zA-Z_-]+:.*?## ' $(MAKEFILE_LIST) | awk 'BEGIN{FS=":.*?## "}{printf "  %-14s %s\n",$$1,$$2}'

test: ## Run unit tests
	python3 -m unittest discover -s app/tests -v

build: ## Build the container image (tests run inside the build)
	docker build --build-arg APP_VERSION=local -t $(IMAGE) app

run: build ## Run the API locally on :8080
	docker run --rm -p 8080:8080 --read-only $(IMAGE)

up: ## Start the full local stack (API, Prometheus, Grafana, ELK)
	docker compose up -d --build

down: ## Stop the local stack
	docker compose down

lint: ## Lint scripts, Terraform and manifests (needs shellcheck, terraform, kubectl)
	shellcheck scripts/*.sh
	terraform fmt -check -recursive terraform
	kubectl kustomize k8s/overlays/$(ENV) > /dev/null

tf-init: ## terraform init for ENV
	./scripts/tf.sh $(ENV) init

tf-plan: ## terraform plan for ENV
	./scripts/tf.sh $(ENV) plan

tf-apply: ## terraform apply the saved plan for ENV
	./scripts/tf.sh $(ENV) apply

addons: ## Install ALB controller, monitoring and logging into the cluster
	./scripts/install-cluster-addons.sh $(ENV)

deploy: ## Deploy IMAGE to ENV
	./scripts/deploy.sh $(ENV) $(IMAGE)

rollback: ## Roll ENV back to the previous release
	./scripts/rollback.sh $(ENV)

smoke: ## Smoke test URL
	./scripts/smoke-test.sh $(URL)

ansible-check: ## Dry-run the Ansible baseline against ENV
	cd ansible && ansible-galaxy collection install -r requirements.yml && \
	  ansible-playbook site.yml -i inventories/$(ENV)/hosts.yml --check --diff

ansible: ## Apply the Ansible baseline to ENV
	cd ansible && ansible-playbook site.yml -i inventories/$(ENV)/hosts.yml
