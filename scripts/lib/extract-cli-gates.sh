#!/usr/bin/env bash
# Print the commands inside the ```cli-gates fenced block of a constitution file, one per line.
# Usage: extract-cli-gates.sh <constitution.md>
set -euo pipefail
file="${1:?usage: extract-cli-gates.sh <constitution.md>}"
awk '/^```cli-gates[[:space:]]*$/{f=1; next} f && /^```[[:space:]]*$/{exit} f && NF' "$file"
