#!/usr/bin/env bash
# Run the latest installer even when the local installer checkout is damaged.
set -euo pipefail
work=$(mktemp -d)
trap 'rm -rf -- "$work"' EXIT
for attempt in 1 2 3; do
    repo="$work/install-$attempt"
    if git -c fetch.fsckObjects=true clone --depth 1 https://github.com/chkg2a/dot-install.git "$repo" &&
       git -C "$repo" fsck --full && test -s "$repo/installer.sh"; then
        bash "$repo/installer.sh" "$@"
        exit 0
    fi
    sleep "$attempt"
done
echo "Could not download dot-install. Existing files were left in place." >&2
exit 1
