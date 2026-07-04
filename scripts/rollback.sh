#!/usr/bin/env bash
set -euo pipefail
helm rollback ts5g -n ts5g || true
