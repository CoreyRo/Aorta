#!/usr/bin/env bash
set -euo pipefail
root=$(cd -P -- "$(dirname -- "$0")" && pwd)
case "$*" in
    '') exec bash "$root/install.sh" --update ;;
    --rollback) exec bash "$root/install.sh" --rollback ;;
    *) echo 'Usage: update.sh [--rollback]' >&2; exit 1 ;;
esac
