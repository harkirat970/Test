#!/usr/bin/env bash
# Build candidate GKI for iQOO I2217, stock build 14517425.
# Not a flash script. Requires Ubuntu x86_64, repo, git, and AOSP CI manifest.
set -Eeuo pipefail
trap 'echo "Build stopped at line $LINENO; do not flash incomplete output." >&2' ERR
[[ $# -ge 1 ]] || { echo "Usage: bash $0 /path/to/manifest_14517425.xml [new-work-directory]"; exit 2; }
manifest=$(realpath "$1")
[[ -s "$manifest" ]] || { echo 'Missing CI manifest'; exit 2; }
work=${2:-$HOME/i2217-droidspaces-build}
mkdir -p "$work"
cd "$work"
[[ ! -e .repo && ! -e common ]] || { echo 'Use a fresh build directory.'; exit 2; }
for tool in repo git patch python3; do command -v "$tool" >/dev/null || { echo "Missing $tool"; exit 2; }; done
repo init -u https://android.googlesource.com/kernel/manifest --depth=1
cp "$manifest" .repo/manifests/i2217-stock.xml
repo init -m i2217-stock.xml --depth=1
repo sync -c -j4 --fail-fast
[[ $(git -C common rev-parse HEAD) == 8ca7f39b1d84* ]] || { echo 'Wrong stock kernel commit; stopping.'; exit 1; }
[[ -f common/build.config.gki.aarch64 && -x build/build.sh ]]
# Keep the reference build separate from the patched build for symbol checks.
export BUILD_CONFIG=common/build.config.gki.aarch64
OUT_DIR="$PWD/out-stock" DIST_DIR="$PWD/dist-stock" build/build.sh 2>&1 | tee stock-build.log

git clone --depth=1 https://github.com/ravindu644/Droidspaces-OSS.git droidspaces-patches
git -C droidspaces-patches rev-parse HEAD > droidspaces-patch-revision.txt
p="$PWD/droidspaces-patches/Documentation/resources/kernel-patches/GKI/below-kernel-6.12"
for f in 001.GKI-below-6.12-fix_sysvipc_kabi_6_7_8.patch 002.5.10_or_lower_use_android_abi_padding_for_posix_mqueue.patch; do
  git -C common apply --check "$p/$f"
  git -C common apply "$p/$f"
done
cfg=common/arch/arm64/configs/gki_defconfig
for opt in SYSVIPC POSIX_MQUEUE IPC_NS PID_NS DEVTMPFS NETFILTER_XT_MATCH_ADDRTYPE; do
  common/scripts/config --file "$cfg" --enable "$opt"
done
# Do not enable CFS_BANDWIDTH or CGROUP_PIDS, nor change module signing or root settings.
git -C common diff > droidspaces-kernel.diff
OUT_DIR="$PWD/out-droidspaces" DIST_DIR="$PWD/dist-droidspaces" build/build.sh 2>&1 | tee droidspaces-build.log
# Compare original exported symbol CRCs with the patched kernel, if both builds provide them.
a=$(find "$PWD/out-stock" "$PWD/dist-stock" -type f -name Module.symvers -print -quit)
b=$(find "$PWD/out-droidspaces" "$PWD/dist-droidspaces" -type f -name Module.symvers -print -quit)
[[ -n "$a" && -n "$b" ]] || { echo 'No Module.symvers: manual ABI review required.'; exit 1; }
python3 - "$a" "$b" <<'PY'
import sys

def symbols(path):
    result = {}
    with open(path) as f:
        for line in f:
            fields = line.split()
            if len(fields) >= 2:
                result[fields[1]] = fields[0]
    return result
old, new = map(symbols, sys.argv[1:])
if not old or not new:
    raise SystemExit('Empty symbol list: manual ABI review required.')
bad = [name for name, crc in old.items() if new.get(name) != crc]
print(f'Original exported symbols checked: {len(old)}; missing or changed: {len(bad)}')
if bad:
    print('\n'.join(bad[:50]))
    raise SystemExit('ABI CRC differences found; do not flash without review.')
PY
find "$PWD/dist-droidspaces" -maxdepth 1 -type f -name 'Image*' -print
printf '\nCandidate kernel built. CRC checks alone do not guarantee compatibility.\nDo not flash the generic AOSP boot.img. Preserve your device-specific boot ramdisk and verify the current firmware, module compatibility, root method, and recovery path first.\n'
