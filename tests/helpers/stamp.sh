#!/usr/bin/env bash
# Test helper: stamp a template from this checkout into DEST.
# Usage: stamp.sh hub|spoke DEST PRODUCT ORG VERSION [SERVICE]
set -euo pipefail
core="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
tier="$1" dest="$2" product="$3" org="$4" version="$5" service="${6:-demo-service}"
exec "$core/scripts/lib/stamp.sh" "$tier" "$core" "$dest" "$product" "$org" "$version" "$service"
