#!/usr/bin/env bash
set -euo pipefail

MANAGER_IP="${1:-}"
IFACE="${2:-}"

if [[ "${EUID}" -ne 0 ]]; then
  echo "Run as root: sudo $0 <WAZUH_MANAGER_IP> <HOST_ONLY_INTERFACE>" >&2
  exit 1
fi
if [[ ! "$MANAGER_IP" =~ ^192\.168\.56\.[0-9]{1,3}$ ]]; then
  echo "Manager IP must be inside the lab subnet 192.168.56.0/24." >&2
  exit 1
fi
if [[ -z "$IFACE" ]] || ! ip link show "$IFACE" >/dev/null 2>&1; then
  echo "Supply the actual host-only interface name from: ip -br link" >&2
  exit 1
fi

apt-get update
apt-get install -y curl ca-certificates gnupg suricata jq openssh-server

# Configure the Wazuh 4.x apt repository and install the agent.
install -d -m 0755 /usr/share/keyrings
curl -fsSL https://packages.wazuh.com/key/GPG-KEY-WAZUH | gpg --dearmor --yes -o /usr/share/keyrings/wazuh.gpg
chmod 0644 /usr/share/keyrings/wazuh.gpg
cat >/etc/apt/sources.list.d/wazuh.list <<'REPO_END'
deb [signed-by=/usr/share/keyrings/wazuh.gpg] https://packages.wazuh.com/4.x/apt/ stable main
REPO_END
apt-get update
WAZUH_MANAGER="$MANAGER_IP" apt-get install -y wazuh-agent

# Install the lab signature.
install -d -m 0755 /etc/suricata/rules
cat >/etc/suricata/rules/local.rules <<'RULE_END'
alert tcp any any -> any any (msg:"LAB Nmap-like TCP SYN scan detected"; flags:S; flow:stateless; detection_filter:track by_src, count 10, seconds 10; classtype:attempted-recon; sid:1000001; rev:1;)
RULE_END

# Ensure Suricata loads local.rules from its rule-files list.
python3 - <<'PY'
from pathlib import Path
import re
p = Path('/etc/suricata/suricata.yaml')
text = p.read_text()
if not re.search(r'(?m)^\s*-\s*local\.rules\s*$', text):
    match = re.search(r'(?m)^rule-files:\s*$', text)
    if not match:
        raise SystemExit('Could not find rule-files: in /etc/suricata/suricata.yaml; add "  - local.rules" manually.')
    insert_at = match.end()
    text = text[:insert_at] + '\n  - local.rules' + text[insert_at:]
p.write_text(text)
PY

# Keep Suricata on the host-only interface only.
systemctl disable --now suricata.service >/dev/null 2>&1 || true
cat >/etc/systemd/system/suricata-lab.service <<UNIT_END
[Unit]
Description=Suricata IDS for isolated SOC home lab
After=network-online.target
Wants=network-online.target

[Service]
Type=simple
ExecStart=/usr/bin/suricata -c /etc/suricata/suricata.yaml -i ${IFACE}
Restart=on-failure
RestartSec=3
LimitNOFILE=65536

[Install]
WantedBy=multi-user.target
UNIT_END

# Add Suricata EVE JSON collection to the Wazuh agent config without replacing existing settings.
python3 - <<'PY'
from pathlib import Path
import xml.etree.ElementTree as ET
p = Path('/var/ossec/etc/ossec.conf')
tree = ET.parse(p)
root = tree.getroot()
for item in root.findall('localfile'):
    if item.findtext('location') == '/var/log/suricata/eve.json':
        break
else:
    local = ET.SubElement(root, 'localfile')
    ET.SubElement(local, 'log_format').text = 'json'
    ET.SubElement(local, 'location').text = '/var/log/suricata/eve.json'
tree.write(p, encoding='utf-8', xml_declaration=True)
PY

systemctl daemon-reload
systemctl enable --now suricata-lab.service
systemctl enable --now wazuh-agent

suricata -T -c /etc/suricata/suricata.yaml -i "$IFACE"

echo
echo "Linux endpoint setup finished. Manager: $MANAGER_IP; Suricata interface: $IFACE"
echo "Check: systemctl status wazuh-agent suricata-lab --no-pager"
echo "Create the lab-only SSH account separately: sudo adduser soclab"
