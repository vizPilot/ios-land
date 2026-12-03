#!/usr/bin/env bash
# Replay the santoni xnu patch series against an xnu-7195 tree and report,
# per patch, whether it applies in order. This measures portability; it does
# not build (building needs macOS + Xcode 16, see xnu/README.md).
#
# A patch is applied only if `git apply --check` passes, so a failure never
# cascades into the next patch: patch N is tested against the accumulated set
# of patches 1..N-1 that already applied.
#
#   XNU7195=/path/to/xnu-7195 tools/rebase-check-7195.sh [TREE] [OUT.csv]
#
# By default it measures the *inherited* series (xnu/patches). Once you start
# forward-porting, point it at the ported set instead:
#
#   PATCHDIR=$PWD/xnu-7195/patches tools/rebase-check-7195.sh
#
# Output columns: patch,status,detail   status ∈ {OK,CONFLICT,APPLY_ERR}
set -uo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
TREE="${1:-${XNU7195:-$ROOT/xnu-7195-src}}"
PATCHES="${PATCHDIR:-$ROOT/xnu/patches}"
REF="${XNU7195_REF:-xnu-7195.141.2}"
OUT="$(realpath -m "${2:-$ROOT/xnu-7195/rebase-report.csv}")"
ERR="$(mktemp -t rebase-err.XXXXXX)"
trap 'rm -f "$ERR"' EXIT

if [[ ! -d "$TREE/.git" ]]; then
	echo "missing xnu tree: $TREE" >&2
	echo "run: $ROOT/xnu-7195/fetch-tree.sh" >&2
	exit 2
fi

# Work from a pristine checkout of the reference tag, without moving the
# caller's branch. Restore whatever was checked out when we are done.
ORIG_REF="$(git -C "$TREE" symbolic-ref -q --short HEAD || git -C "$TREE" rev-parse HEAD)"
restore_tree() {
	if git -C "$TREE" show-ref --verify --quiet "refs/heads/$ORIG_REF"; then
		git -C "$TREE" checkout -q "$ORIG_REF" 2>/dev/null || true
	else
		git -C "$TREE" checkout -q --detach "$ORIG_REF" 2>/dev/null || true
	fi
}
trap 'restore_tree; rm -f "$ERR"' EXIT

cd "$TREE"
if [[ -n "$(git status --porcelain)" ]]; then
	echo "resetting dirty tree $TREE" >&2
	git reset -q --hard
	git clean -qfd
fi
git checkout -q --detach "$REF" || { echo "cannot check out $REF in $TREE" >&2; exit 2; }
git reset -q --hard "$REF"
git clean -qfd

# ORDER overrides the lexicographic glob; numeric filenames alone are not a
# valid application order for this port.
if [[ -f "$PATCHES/ORDER" ]]; then
	PLIST=()
	while IFS= read -r line; do
		[[ -z "$line" || "$line" == \#* ]] && continue
		PLIST+=("$PATCHES/$line")
	done <"$PATCHES/ORDER"
else
	PLIST=("$PATCHES"/*.patch)
fi

printf 'patch,status,detail\n' >"$OUT"
ok=0
bad=0
for p in "${PLIST[@]}"; do
	n="$(basename "$p")"
	if git apply --check "$p" >"$ERR" 2>&1; then
		if git apply "$p" 2>"$ERR"; then
			printf '%s,OK,\n' "$n" >>"$OUT"
			ok=$((ok + 1))
		else
			printf '%s,APPLY_ERR,%s\n' "$n" "$(head -1 "$ERR" | sed 's/,/;/g')" >>"$OUT"
			bad=$((bad + 1))
		fi
	else
		d="$(grep -m1 -E 'error:|does not apply|No such file|No existe|corrupt' "$ERR" \
			| sed 's/,/;/g' | cut -c1-140)"
		printf '%s,CONFLICT,%s\n' "$n" "$d" >>"$OUT"
		bad=$((bad + 1))
	fi
done

# Leave the tree clean for the next run; the EXIT trap restores the branch.
git reset -q --hard "$REF" || true
git clean -qfd || true

printf 'applied=%d failed=%d report=%s\n' "$ok" "$bad" "$OUT"
