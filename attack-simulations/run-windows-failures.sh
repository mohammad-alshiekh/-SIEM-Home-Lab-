#!/usr/bin/env bash
set -euo pipefail
TARGET="${1:-192.168.56.30}"
if [[ ! "$TARGET" =~ ^192\.168\.56\.[0-9]{1,3}$ ]]; then
  echo "Refusing target outside the isolated lab subnet 192.168.56.0/24: $TARGET" >&2
  exit 1
fi
command -v smbclient >/dev/null || { echo 'Install smbclient first: sudo apt install smbclient' >&2; exit 1; }
# This is intentionally a fake password. Never place a real password in this script.
WRONG_PASSWORD='Definitely-Not-The-Lab-Password-123!'
echo "Generating six intentionally failed SMB logons against isolated Windows lab target $TARGET."
for attempt in {1..6}; do
  echo "Attempt $attempt/6"
  smbclient -L "//$TARGET" -U "soclab%${WRONG_PASSWORD}" -m SMB3 >/dev/null 2>&1 || true
done
echo 'Finished. Check Windows Security Event ID 4625 and Wazuh rule 100110.'
