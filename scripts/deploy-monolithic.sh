#!/usr/bin/env bash
set -euo pipefail
helm dependency build charts/ts5g
helm upgrade --install ts5g charts/ts5g -n ts5g --create-namespace -f environments/monolithic/values.yaml
