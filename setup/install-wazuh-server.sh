#!/usr/bin/env bash
set -euo pipefail

# Wazuh 4.14 stable branch installation assistant; run on a fresh Ubuntu Server VM.
if [[ "${EUID}" -ne 0 ]]; then
  echo "Run as root: sudo $0" >&2
  exit 1
fi

if ! grep -qi 'Ubuntu' /etc/os-release; then
  echo "This starter script is intended for Ubuntu Server. Use the official Wazuh guide for other OSes." >&2
  exit 1
fi

apt-get update
apt-get install -y curl ca-certificates gnupg
cd /tmp
curl -fsSLO https://packages.wazuh.com/4.14/wazuh-install.sh
bash ./wazuh-install.sh -a

echo
echo "Wazuh all-in-one installation finished. Save the generated credentials securely."
echo "Dashboard URL: https://192.168.56.10 (assuming the SIEM host-only IP is configured as planned)."
