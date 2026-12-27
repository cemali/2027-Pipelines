# The pipeline runs these same targets, so a pass here means a pass there.
SHELL := /bin/bash
export PATH := $(CURDIR)/.tools/bin:$(CURDIR)/.venv/bin:$(PATH)
STACKS := infra/bootstrap infra/app

.PHONY: setup lint test audit sast scan policy check image scan-image dast lock

setup: ## Install pinned tools and Python packages
	./scripts/install-tools.sh
	python3 -m venv .venv
	cd web && npm ci --no-fund
	pip install --quiet --require-hashes -r scripts/requirements.txt
	pip install --quiet --require-hashes -r ansible/requirements.txt
	python3 -m venv .tools/semgrep
	.tools/semgrep/bin/pip install --quiet --no-deps --require-hashes -r security/requirements.txt

lint:
	cd web && npm run lint
	ruff check .
	ruff format --check .
	hadolint web/Dockerfile security/zap/Dockerfile
	actionlint
	terraform fmt -check -recursive infra
	set -e; for stack in $(STACKS); do \
	  terraform -chdir=$$stack init -backend=false -input=false >/dev/null; \
	  terraform -chdir=$$stack validate; \
	done
	tflint --recursive --chdir=infra
	cd ansible && ansible-lint --offline --profile production

test:
	cd web && npm test
	pytest --quiet
	set -e; for stack in $(STACKS); do \
	  terraform -chdir=$$stack init -backend=false -input=false >/dev/null; \
	  terraform -chdir=$$stack test; \
	done

audit: ## Known vulnerabilities in npm packages, including the ones only used to build
	cd web && npm audit --audit-level=high

sast: ## Semgrep reads the code
	PATH="$(CURDIR)/.tools/semgrep/bin:$$PATH" ./scripts/sast.sh

scan: ## Secrets, all dependencies and infrastructure code
	gitleaks git --redact --no-banner .
	trivy fs --scanners vuln --severity HIGH,CRITICAL --exit-code 1 --skip-dirs .venv --skip-dirs .tools --skip-dirs web/node_modules .
	trivy config --severity HIGH,CRITICAL --exit-code 1 --ignorefile .trivyignore.yaml --skip-dirs .venv --skip-dirs .tools --skip-dirs web/node_modules .

policy: ## Conftest: test the policies, then apply the ones that need no plan
	conftest fmt --check policy
	conftest verify --policy policy/terraform
	conftest test --policy policy/workflows .github/workflows/*.yml
	conftest test --policy policy/docker web/Dockerfile security/zap/Dockerfile

check: lint test audit sast scan policy

image:
	docker build --provenance=false --tag bluegreen-demo:local web

scan-image: image
	trivy image --severity HIGH,CRITICAL --ignore-unfixed --exit-code 1 bluegreen-demo:local

dast: image ## OWASP ZAP attacks a running copy of the image
	./scripts/dast.sh bluegreen-demo:local

lock: ## Refresh the pinned Python packages (needs uv)
	cd security && uv pip compile --override overrides.txt --python-version 3.13 --generate-hashes --custom-compile-command "make lock" requirements.in -o requirements.txt
	cd scripts && uv pip compile --python-version 3.13 --generate-hashes --custom-compile-command "make lock" requirements.in -o requirements.txt
	cd ansible && uv pip compile --python-version 3.13 --generate-hashes --custom-compile-command "make lock" requirements.in -o requirements.txt
