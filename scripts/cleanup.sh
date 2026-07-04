#!/usr/bin/env bash
set -euo pipefail
helm uninstall ts5g -n ts5g || true
