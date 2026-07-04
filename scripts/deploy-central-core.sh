#!/usr/bin/env bash
set -euo pipefail
helm dependency build charts/ts5g-core
helm upgrade --install ts5g-core charts/ts5g-core -n ts5g-core --create-namespace -f environments/central-core/values.yaml
