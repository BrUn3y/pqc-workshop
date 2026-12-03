#!/usr/bin/env bash
set -euo pipefail
export LC_ALL=C

openssl=${OPENSSL_BIN:-openssl}

printf '== Operating system ==\n'
if [[ -r /etc/os-release ]]; then
  sed -n 's/^PRETTY_NAME=//p' /etc/os-release
else
  uname -srm
fi

printf '\n== OpenSSH client capabilities (not negotiated) ==\n'
if command -v ssh >/dev/null; then
  ssh -V 2>&1
  ssh -Q kex | awk '/^(mlkem|sntrup)/ { print; found=1 } END { if (!found) print "No ML-KEM or sntrup hybrid KEX reported." }'
else
  printf 'SSH client not installed.\n'
fi

printf '\n== OpenSSL capabilities (not service configuration) ==\n'
if command -v "$openssl" >/dev/null; then
  "$openssl" version
  "$openssl" list -kem-algorithms | awk '/ML-KEM/ { print; found=1 } END { if (!found) print "No ML-KEM reported." }'
  "$openssl" list -signature-algorithms | awk '/ML-DSA|SLH-DSA/ { print; found=1 } END { if (!found) print "No ML-DSA or SLH-DSA reported." }'
else
  printf 'OpenSSL command not installed.\n'
fi

printf '\nManual inventory: record TLS certificate key types and negotiated groups,\n'
printf 'SSH server policy, VPN/IKE proposals, signing keys and long-lived backups.\n'
