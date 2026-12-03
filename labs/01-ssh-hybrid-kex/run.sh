#!/usr/bin/env bash
set -euo pipefail
export LC_ALL=C
umask 077

port=${SSH_PORT:-22222}
username=$(id -un)
algorithm=mlkem768x25519-sha256
sshd=/usr/sbin/sshd
privileged=()
if (( EUID != 0 )); then
  privileged=(sudo)
fi

if [[ ! -x $sshd ]]; then
  printf 'Install openssh-server before running this lab.\n' >&2
  exit 1
fi
if [[ ! $port =~ ^[1-9][0-9]{3,4}$ ]] || (( port < 1024 || port > 65535 )); then
  printf 'SSH_PORT must be between 1024 and 65535.\n' >&2
  exit 1
fi
if ! ssh -Q kex | grep -qx "$algorithm"; then
  printf 'The client must support %s (OpenSSH 9.9+). Use Ubuntu 26.04 LTS for this lab.\n' "$algorithm" >&2
  exit 1
fi

work=$(mktemp -d "$HOME/.pqc-ssh.XXXXXXXX")
cleanup() {
  local daemon_pid
  if [[ -s $work/sshd.pid ]]; then
    daemon_pid=$("${privileged[@]}" cat "$work/sshd.pid")
    if [[ $daemon_pid =~ ^[1-9][0-9]*$ ]]; then
      "${privileged[@]}" kill -- "$daemon_pid" 2>/dev/null || true
    fi
  fi
  rm -rf -- "$work"
}
trap cleanup EXIT
trap 'exit 130' INT
trap 'exit 143' TERM

ssh-keygen -q -t ed25519 -N '' -f "$work/host"
ssh-keygen -q -t ed25519 -N '' -f "$work/user"
printf '[127.0.0.1]:%s %s\n' "$port" "$(cat "$work/host.pub")" > "$work/known_hosts"
cat > "$work/sshd_config" <<EOF
AddressFamily inet
ListenAddress 127.0.0.1
Port $port
PidFile "$work/sshd.pid"
HostKey "$work/host"
AuthorizedKeysFile "$work/user.pub"
AllowUsers $username
KexAlgorithms $algorithm
UsePAM yes
PermitRootLogin prohibit-password
PasswordAuthentication no
KbdInteractiveAuthentication no
DisableForwarding yes
EOF

if [[ ! -d /run/sshd ]]; then
  "${privileged[@]}" install -d -m 0755 /run/sshd
fi
"${privileged[@]}" "$sshd" -t -f "$work/sshd_config"
"${privileged[@]}" "$sshd" -f "$work/sshd_config" -E "$work/sshd.log" || {
  "${privileged[@]}" cat "$work/sshd.log" >&2
  exit 1
}

printf 'Client version and supported KEX:\n'
ssh -V
ssh -Q kex | grep -E '^(mlkem|sntrup)'
printf '\nNegotiated with the temporary server:\n'
if ! ssh -F /dev/null -v -p "$port" -i "$work/user" \
    -o BatchMode=yes -o ConnectTimeout=5 -o IdentitiesOnly=yes \
    -o GlobalKnownHostsFile=/dev/null -o UserKnownHostsFile="$work/known_hosts" \
    -o StrictHostKeyChecking=yes -o KexAlgorithms="$algorithm" \
    "$username@127.0.0.1" true 2> "$work/client.log"; then
  cat "$work/client.log" >&2
  "${privileged[@]}" cat "$work/sshd.log" >&2
  exit 1
fi
tr -d '\r' < "$work/client.log" > "$work/negotiated.log"
grep -Fx "debug1: kex: algorithm: $algorithm" "$work/negotiated.log"
grep -Fx 'debug1: kex: host key algorithm: ssh-ed25519' "$work/negotiated.log"
