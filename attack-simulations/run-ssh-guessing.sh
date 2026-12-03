#!/usr/bin/env bash
set -euo pipefail
TARGET="${1:-192.168.56.20}"
SCRIPT_DIR="$(cd -- "$(dirname -- "$0")" && pwd)"
if [[ ! "$TARGET" =~ ^192\.168\.56\.[0-9]{1,3}$ ]]; then
  echo "Refusing target outside the isolated lab subnet 192.168.56.0/24: $TARGET" >&2
  exit 1
fi
command -v hydra >/dev/null || { echo 'Install hydra first: sudo apt install hydra' >&2; exit 1; }
[[ -f "$SCRIPT_DIR/passwords.txt" ]] || { echo 'Missing passwords.txt in attack-simulations/' >&2; exit 1; }
echo "Sending a small, rate-limited set of invalid SSH guesses to lab target $TARGET (user soclab)."
echo 'Ensure soclab is a disposable lab account and its real password is NOT in passwords.txt.'
hydra -l soclab -P "$SCRIPT_DIR/passwords.txt" -t 2 -W 2 -f "ssh://$TARGET"
