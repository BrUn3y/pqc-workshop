#!/usr/bin/env bash
set -euo pipefail

prefix=${1:?Provide a temporary installation directory.}
if openssl list -kem-algorithms 2>/dev/null | grep -F ML-KEM-768 >/dev/null &&
   openssl list -tls1_3 -tls-groups 2>/dev/null | grep -F X25519MLKEM768 >/dev/null; then
  command -v openssl
  exit 0
fi

version=3.5.10
sha256=809c73022dfbda5dc7c6c6908cb838d59cbbace61c02f4e6b5cbf0b3c456ca03
archive=openssl-$version.tar.gz
work=$(mktemp -d)
trap 'rm -rf -- "$work"' EXIT

cd "$work"
printf 'Building OpenSSL %s locally (this can take a few minutes).\n' "$version" >&2
curl -fsSL --retry 3 --connect-timeout 15 --max-time 180 \
  "https://github.com/openssl/openssl/releases/download/openssl-$version/$archive" -o "$archive"
printf '%s  %s\n' "$sha256" "$archive" | sha256sum -c >&2
tar xzf "$archive"
cd "openssl-$version"
if ! (./Configure --prefix="$prefix" --openssldir="$prefix/ssl" no-shared no-tests &&
      make -s -j 4 build_sw && make -s install_sw install_ssldirs) > "$work/build.log" 2>&1; then
  tail -n 60 "$work/build.log" >&2
  exit 1
fi
printf '%s\n' "$prefix/bin/openssl"
