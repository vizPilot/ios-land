#!/usr/bin/env bash
# Fetch the pristine XNU source tree for the iOS 14 line.
#
# iOS 14.8 (18H17) / 14.8.1 ship xnu-7195.141.2. This is the base the
# santoni patch series must be forward-ported onto before any iOS 14
# userland can be paired with it.
#
# The tree is NOT vendored in this repo (it is ~86 MiB and has its own
# history). Clone it next to the repo, or anywhere, and pass the path to
# tools/rebase-check-7195.sh.
#
#   ./xnu-7195/fetch-tree.sh [DEST]
#   XNU7195=/path/to/xnu-7195 tools/rebase-check-7195.sh
set -euo pipefail

TAG="xnu-7195.141.2"
DEST="${1:-$(cd "$(dirname "$0")/.." && pwd)/xnu-7195-src}"

if [[ -d "$DEST/.git" ]]; then
	echo "tree already present: $DEST" >&2
else
	git clone --depth 1 --branch "$TAG" \
		https://github.com/apple-oss-distributions/xnu.git "$DEST"
fi

echo "$DEST"
