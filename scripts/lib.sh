# shellcheck shell=bash
# Helpers the other scripts source; it does nothing run alone.

die() { echo "error: $*" >&2; exit 1; }

# quote <value>: the value as a double-quoted curl config string.
quote() {
    local v="${1//\\/\\\\}"
    printf '"%s"' "${v//\"/\\\"}"
}
