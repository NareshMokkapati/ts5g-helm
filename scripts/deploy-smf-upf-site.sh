#!/usr/bin/env bash
set -euo pipefail
SITE=${SITE:-site-a}
helm dependency build charts/smf-upf-pair
helm upgrade --install ${SITE} charts/smf-upf-pair -n ${SITE} --create-namespace -f environments/smf-upf-sites/values-${SITE}.yaml
