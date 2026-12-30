#!/usr/bin/env bash
# Run on the release host after verifying the APK locally.
set -euo pipefail
if [[ $# != 3 || ! $1 =~ ^[1-9][0-9]{0,2}$ || ! $3 =~ ^[A-Fa-f0-9]{64}$ ]]; then
    echo "Usage: bash publish_android.sh BUILD APK SHA256" >&2
    exit 2
fi
dir=/var/lib/starry/releases
target="v$1.apk"
work=$(mktemp -d "$dir/.publish.XXXXXXXX")
trap 'rm -f "$work/package.apk" "$work/current.apk"; rmdir "$work"' EXIT
install -m 640 "$2" "$work/package.apk"
printf '%s  %s\n' "$3" "$work/package.apk" | sha256sum -c -
exec 9>"$dir/.publish.lock"
flock -x 9
previous=$(readlink "$dir/current.apk")
[[ $previous =~ ^v([0-9]+)\.apk$ && $1 -gt ${BASH_REMATCH[1]} ]] || {
    echo "Build must be newer than $previous" >&2
    exit 1
}
ln "$work/package.apk" "$dir/$target"
ln -s "$target" "$work/current.apk"
mv -Tf "$work/current.apk" "$dir/current.apk"
echo "Published $target (previously $previous)"
