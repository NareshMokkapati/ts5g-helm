#!/usr/bin/env bash
set -euo pipefail
kubectl get pods -A -l app.kubernetes.io/part-of=ts5g
kubectl get svc -A -l app.kubernetes.io/part-of=ts5g
helm list -A | grep -E '(^ts5g|^ts5g-core|^upf-|^site-)' || true
