#!/usr/bin/env bash
set -euo pipefail

sdk_dir=$(mktemp -d)
trap 'rm -rf -- "$sdk_dir"' EXIT
archive_pipe="$sdk_dir/flutter.tar.xz.pipe"
archive_hash='4ad17fc8462fbcef2ba19ff4a78c0a16b7147fde1add8578e267ea62cdb92678'

mkfifo "$archive_pipe"
printf '%s  %s\n' "$archive_hash" "$archive_pipe" | sha256sum --check - &
checksum_pid=$!

curl -fsSL https://storage.googleapis.com/flutter_infra_release/releases/stable/linux/flutter_linux_3.50.1-stable.tar.xz |
  tee "$archive_pipe" |
  tar -xJf - --ignore-zeros -C "$sdk_dir" --strip-components=1 \
    --exclude='flutter/bin/cache/artifacts/engine/android-*' \
    --exclude='flutter/bin/cache/artifacts/gradle_wrapper' \
    --exclude='flutter/examples' \
    --no-wildcards-match-slash \
    --exclude='flutter/packages/*/test'

wait "$checksum_pid"

"$sdk_dir/bin/flutter" create . --platforms web --project-name kazeki_market --no-pub
sed -i 's|<title>.*</title>|<title>Kazeki Market</title>|' web/index.html
sed -i 's|content="#[0-9A-Fa-f]*"|content="#0E0F14"|' web/index.html
"$sdk_dir/bin/flutter" build web --release
