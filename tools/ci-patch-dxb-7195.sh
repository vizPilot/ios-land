#!/usr/bin/env bash
set -euo pipefail
# Patch a darwin-xnu-build checkout (cwd = dxb/) to build our xnu-7195 port.
# Expects: ../xnu-7195/patches/ORDER and ../xnu-7195/patches/*.patch present
# (relative to repo root) and WORKSPACE env pointing at repo root.
WORKSPACE="${1:?usage: ci-patch-dxb-7195.sh <workspace> <dxb-dir>}"
DXB="${2:?usage: ci-patch-dxb-7195.sh <workspace> <dxb-dir>}"

mkdir -p "$DXB/patches/7195"
: > "$DXB/patches/7195/.keep"
cp "$WORKSPACE/xnu-7195/patches/ORDER" "$DXB/patches/7195/ORDER"
cp "$WORKSPACE"/xnu-7195/patches/*.patch "$DXB/patches/7195/"
# dxb runs patches/*.sh before applying *.patch; BearSSL and libpthread
# sources are fetched at pinned commits by these scripts, not stored in git.
if compgen -G "$WORKSPACE"'/xnu-7195/patches/*.sh' >/dev/null; then
	cp "$WORKSPACE"/xnu-7195/patches/*.sh "$DXB/patches/7195/"
fi

python3 - "$DXB/build.sh" <<'PY'
import pathlib, sys
p = pathlib.Path(sys.argv[1])
s = p.read_text()

old = """        for PATCH in "${PATCH_DIR}"/*.patch; do
            if APPLY_CHECK=$(git apply --check "$PATCH" 2>&1); then
                running "Applying patch: ${PATCH}"
                git apply "$PATCH"
            else
                warning "Skipping patch ${PATCH} (already upstream, previously applied, or malformed): ${APPLY_CHECK}"
            fi
        done"""
new = """        if [ -f "${PATCH_DIR}/ORDER" ]; then
            while IFS= read -r _p || [ -n "$_p" ]; do
                [ -z "$_p" ] && continue
                case "$_p" in \\#*) continue ;; esac
                PATCH="${PATCH_DIR}/${_p}"
                if APPLY_CHECK=$(git apply --check "$PATCH" 2>&1); then
                    running "Applying patch: ${PATCH}"
                    git apply "$PATCH"
                else
                    warning "Skipping patch ${PATCH} (already upstream, previously applied, or malformed): ${APPLY_CHECK}"
                    echo "ORDER_PATCH_SKIPPED:${_p}:${APPLY_CHECK}" >> "${WORK_DIR}/../patch-apply.log"
                fi
            done < "${PATCH_DIR}/ORDER"
        else
            for PATCH in "${PATCH_DIR}"/*.patch; do
                if APPLY_CHECK=$(git apply --check "$PATCH" 2>&1); then
                    running "Applying patch: ${PATCH}"
                    git apply "$PATCH"
                else
                    warning "Skipping patch ${PATCH} (already upstream, previously applied, or malformed): ${APPLY_CHECK}"
                fi
            done
        fi"""
assert old in s, 'patch-apply block not found in dxb/build.sh'
s = s.replace(old, new)

s = s.replace("""        '12.5' | '13.0' | '13.1' | '13.2' | '13.3' | '13.4' | '13.5' | '14.0' | '14.1' | '14.2' | '14.3')
            PATCH_DIR="${WORK_DIR}/patches"
            ;;""",
"""        '12.5' | '13.0' | '13.1' | '13.2' | '13.3' | '13.4' | '13.5' | '14.0' | '14.1' | '14.2' | '14.3')
            PATCH_DIR="${WORK_DIR}/patches/7195"
            ;;""")

s = s.replace("""        XNU_VERSION=$(curl -s $RELEASE_URL | jq -r '.projects[] | select(.project=="xnu") | .tag')
        git clone --branch "${XNU_VERSION}" https://github.com/apple-oss-distributions/xnu.git "${WORK_DIR}/xnu\"""",
"""        XNU_VERSION="${XNU_TAG:-xnu-7195.141.2}"
        git clone --branch "${XNU_VERSION}" --depth 1 https://github.com/apple-oss-distributions/xnu.git "${WORK_DIR}/xnu\"""")
p.write_text(s)
print('patched dxb/build.sh')
PY

# libfirehose_kernel is built arm64e-only; target is plain arm64.
sed -i '' 's/ARCHS="x86_64 arm64e" VALID_ARCHS="x86_64 arm64e"/ARCHS="arm64" VALID_ARCHS="arm64" OTHER_CFLAGS="-mkernel -nostdinc -Wno-packed -mcpu=cortex-a53"/' "$DXB/build.sh"
grep -q 'OTHER_CFLAGS="-mkernel -nostdinc -Wno-packed -mcpu=cortex-a53"' "$DXB/build.sh"

# Route compiler through ccache wrappers.
sed -i '' 's|export CC="$(xcrun -find clang)"|export CC="$CCACHE_WRAP/clang"|; s|export CXX="$(xcrun -find clang++)"|export CXX="$CCACHE_WRAP/clang++"|' "$DXB/build.sh"
grep -q 'export CC="$CCACHE_WRAP/clang"' "$DXB/build.sh"

echo "staged patches:"; ls "$DXB/patches/7195/"*.patch | wc -l
echo "order:"; wc -l < "$DXB/patches/7195/ORDER"
