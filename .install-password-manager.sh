#!/bin/sh
# Deprecated: older generated configs still point here. Remove once every machine has re-run `chezmoi init`.
exec "$(dirname "$0")/.bootstrap.sh" "$@"
