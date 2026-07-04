#!/usr/bin/env bash
set -euo pipefail
SITE=${SITE:-site-a}
SITE_ID=${SITE#site-}
helm upgrade --install upf-${SITE_ID} charts/upf -n upf-${SITE} --create-namespace -f environments/upf-sites/values-upf-${SITE}.yaml
