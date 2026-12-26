.PHONY: test test-go test-python test-robot test-enclave \
        lint infra-plan infra-apply infra-verify infra-destroy cost-guard bootstrap \
        run-gateway docker-gateway \
        infra-plan-aws infra-apply-aws infra-verify-aws infra-destroy-aws cost-guard-aws \
        infra-plan-gcp infra-apply-gcp infra-verify-gcp infra-destroy-gcp cost-guard-gcp

PYTHON := python3
GO := go
GNSS := ../gnss-spoofing-jamming-early-warning

test: test-go test-python test-enclave

test-go:
	cd src/gateway && $(GO) test ./...

test-python:
	cd src/telemetry && $(PYTHON) -m pytest test_ingestion.py -v
	cd src/audit-ingest && $(PYTHON) -m pytest main_test.py -v

test-enclave:
	cd src/enclave && cargo test

test-robot:
	robot --outputdir tests/robot/results tests/robot/security.robot

lint:
	cd src/gateway && $(GO) vet ./...
	ruff check src/telemetry src/audit-ingest

cost-guard:
	bash deploy/scripts/cost-guard.sh

bootstrap:
	bash deploy/scripts/bootstrap-tools.sh

infra-plan: cost-guard
	cd deploy/ansible && ansible-playbook playbooks/preflight.yml

infra-apply:
	cd deploy/ansible && ansible-playbook playbooks/apply.yml -e confirm=true

infra-verify:
	cd deploy/ansible && ansible-playbook playbooks/verify.yml

infra-destroy:
	cd deploy/ansible && ansible-playbook playbooks/teardown.yml -e confirm=true

cost-guard-gcp: cost-guard
infra-plan-gcp: infra-plan
infra-apply-gcp: infra-apply
infra-verify-gcp: infra-verify
infra-destroy-gcp: infra-destroy
cost-guard-aws:
	$(MAKE) -C $(GNSS) cost-guard
infra-plan-aws:
	$(MAKE) -C $(GNSS) infra-plan
infra-apply-aws:
	$(MAKE) -C $(GNSS) infra-apply
infra-verify-aws:
	$(MAKE) -C $(GNSS) infra-verify
infra-destroy-aws:
	$(MAKE) -C $(GNSS) infra-destroy

run-gateway:
	cd src/gateway && $(GO) run .

docker-gateway:
	docker build -t sztab-gateway:local src/gateway
