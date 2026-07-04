#!/usr/bin/env bash
set -euo pipefail
helm lint charts/ts5g
helm lint charts/ts5g-core
helm lint charts/upf
helm lint charts/smf-upf-pair
helm template ts5g charts/ts5g -f environments/monolithic/values.yaml >/tmp/ts5g-rendered.yaml
helm template ts5g-core charts/ts5g-core -f environments/central-core/values.yaml >/tmp/ts5g-core-rendered.yaml
helm template upf-site-a charts/upf -f environments/upf-sites/values-upf-site-a.yaml >/tmp/upf-site-a-rendered.yaml
helm template site-a charts/smf-upf-pair -f environments/smf-upf-sites/values-site-a.yaml >/tmp/smf-upf-site-a-rendered.yaml
