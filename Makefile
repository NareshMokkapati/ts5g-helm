NAMESPACE ?= ts5g
RELEASE ?= ts5g
VALUES ?= environments/monolithic/values.yaml
.PHONY: deps lint template install validate

deps:
	helm dependency build charts/ts5g
lint: deps
	helm lint charts/ts5g -f $(VALUES)
template: deps
	helm template $(RELEASE) charts/ts5g -n $(NAMESPACE) -f $(VALUES)
install: deps
	helm upgrade --install $(RELEASE) charts/ts5g -n $(NAMESPACE) --create-namespace -f $(VALUES)
validate: lint template
