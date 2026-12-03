#!/usr/bin/env bash
set -euo pipefail
TARGET="${1:-192.168.56.20}"
if [[ ! "$TARGET" =~ ^192\.168\.56\.[0-9]{1,3}$ ]]; then
  echo "Refusing target outside the isolated lab subnet 192.168.56.0/24: $TARGET" >&2
  exit 1
fi
command -v nmap >/dev/null || { echo 'Install nmap first: sudo apt install nmap' >&2; exit 1; }
echo "Running a small TCP SYN scan against lab target $TARGET (ports 1-200)."
sudo nmap -n -sS -Pn -p 1-200 --min-rate 20 "$TARGET"
