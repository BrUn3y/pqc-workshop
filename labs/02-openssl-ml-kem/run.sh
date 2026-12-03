#!/usr/bin/env bash
set -euo pipefail
export LC_ALL=C
umask 077

openssl=${OPENSSL_BIN:-openssl}
group=X25519MLKEM768
mode=${1:-all}
case $mode in
  kem|tls|all) ;;
  *) printf 'Usage: %s [kem|tls|all]\n' "$0" >&2; exit 2 ;;
esac

if ! "$openssl" list -kem-algorithms | grep -F ML-KEM-768 >/dev/null; then
  printf 'ML-KEM-768 unavailable. Use OpenSSL 3.5+ or set OPENSSL_BIN.\n' >&2
  exit 1
fi

work=$(mktemp -d)
server_pid=
cleanup() {
  if [[ -n $server_pid ]]; then
    kill "$server_pid" 2>/dev/null || true
    wait "$server_pid" 2>/dev/null || true
  fi
  rm -rf -- "$work"
}
trap cleanup EXIT
trap 'exit 130' INT
trap 'exit 143' TERM

run_kem() {
  "$openssl" genpkey -algorithm ML-KEM-768 -out "$work/kem.key"
  "$openssl" pkey -in "$work/kem.key" -pubout -out "$work/kem.pub"
  "$openssl" pkeyutl -encap -pubin -inkey "$work/kem.pub" \
    -out "$work/ciphertext" -secret "$work/sender.secret"
  "$openssl" pkeyutl -decap -inkey "$work/kem.key" \
    -in "$work/ciphertext" -secret "$work/receiver.secret"
  cmp "$work/sender.secret" "$work/receiver.secret"
  printf 'ML-KEM-768: encapsulated and decapsulated secrets match (%s bytes).\n' \
    "$(wc -c < "$work/receiver.secret" | tr -d ' ')"
}

run_tls() {
  local attempt port= line=
  "$openssl" req -x509 -newkey ed25519 -noenc -days 1 -subj /CN=localhost \
    -addext subjectAltName=DNS:localhost -keyout "$work/tls.key" -out "$work/tls.crt"

  "$openssl" s_server -accept 127.0.0.1:0 -tls1_3 -groups "$group" \
    -cert "$work/tls.crt" -key "$work/tls.key" -www -naccept 1 > "$work/server.log" 2>&1 &
  server_pid=$!
  for attempt in {1..50}; do
    port=$(sed -n 's/^ACCEPT 127\.0\.0\.1:\([0-9][0-9]*\)$/\1/p' "$work/server.log")
    [[ -z $port ]] || break
    kill -0 "$server_pid" 2>/dev/null || break
    sleep 0.1
  done
  if [[ -z $port ]]; then
    cat "$work/server.log" >&2
    return 1
  fi

  if ! printf 'GET / HTTP/1.0\r\n\r\n' | "$openssl" s_client -connect "127.0.0.1:$port" \
    -servername localhost -verify_hostname localhost -verify_return_error \
    -CAfile "$work/tls.crt" -tls1_3 -groups "$group" -brief -ign_eof \
    > "$work/http.log" 2> "$work/client.log"; then
    cat "$work/client.log" "$work/server.log" >&2
    return 1
  fi
  cat "$work/client.log"
  grep -Fxq 'Protocol version: TLSv1.3' "$work/client.log"
  grep -Fxq 'Verification: OK' "$work/client.log"
  grep -Fxq "Negotiated TLS1.3 group: $group" "$work/client.log"
  read -r line < "$work/http.log"
  [[ $line == 'HTTP/1.0 200 '* ]]
  printf '%s\n' "${line%$'\r'}"
  wait "$server_pid"
  server_pid=
}

"$openssl" version
if [[ $mode != tls ]]; then run_kem; fi
if [[ $mode != kem ]]; then run_tls; fi
