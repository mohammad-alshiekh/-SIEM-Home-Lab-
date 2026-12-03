# SIEM Home Lab — Threat Detection & Incident Investigation

A small, isolated SOC lab using Wazuh, Suricata, Ubuntu, Windows, and Kali Linux.

> **Safety scope:** Run the attack scripts only against the disposable VirtualBox lab targets on the host-only network `192.168.56.0/24`. Do not change the target checks to scan public or third-party systems.

## 1. Hardware plan (16 GB RAM / Ryzen 7 5800-series)

Wazuh's current Quickstart guidance recommends 4 vCPU, 8 GiB RAM, and 50 GB storage for a small 1–25-agent deployment. Use this as the baseline for the all-in-one Wazuh VM.

| Machine | OS | RAM | vCPU | Disk | Lab IP |
|---|---|---:|---:|---:|---|
| SIEM | Ubuntu Server 24.04 LTS | 8 GB | 4 | 80 GB | `192.168.56.10` |
| Linux endpoint + Suricata sensor | Ubuntu Server 24.04 LTS | 1.5–2 GB | 1 | 25 GB | `192.168.56.20` |
| Windows endpoint | Windows 10/11 | 3–4 GB | 2 | 50 GB | `192.168.56.30` |
| Attacker | Kali Linux host (recommended) | Host RAM | — | — | Host-only adapter address, usually `192.168.56.1` |

With 16 GB, **do not run all VMs at once**. Keep the SIEM on and power on only one endpoint at a time. Use your Kali host as the attacker on the host-only adapter; this avoids spending another 2 GB on a Kali VM. The targets remain your own VMs.

If Kali must be a VM, run only one target at a time and reduce the SIEM VM to 6 GB only as a constrained lab compromise; this is below Wazuh's published 8 GiB recommendation and may be slow or unstable.

## 2. VirtualBox network

Create a **Host-only Network** in VirtualBox:

- IPv4 network: `192.168.56.0/24`
- Host address: `192.168.56.1` (or note the actual address assigned to Kali)
- DHCP: optional; static addresses are recommended for the three VMs.
- Attach each VM to this host-only network.
- During installation only, you may temporarily add a NAT adapter for OS updates. Remove/disable NAT before attack simulations.
- Do not use Bridged networking for this project.

Static addresses:

- Wazuh: `192.168.56.10/24`
- Ubuntu sensor: `192.168.56.20/24`
- Windows: `192.168.56.30/24`

Confirm from Kali:

```bash
ip -br address
ip route
ping -c 2 192.168.56.10
ping -c 2 192.168.56.20
```

## 3. Build the SIEM VM

Install Ubuntu Server 24.04 LTS in the SIEM VM. Give it the hardware allocation in the table above and configure its host-only address as `192.168.56.10`.

Copy `setup/install-wazuh-server.sh` to the SIEM VM and run:

```bash
chmod +x install-wazuh-server.sh
sudo ./install-wazuh-server.sh
```

The script downloads Wazuh's official 4.14 installation assistant and performs an all-in-one installation. Save the generated dashboard credentials in a password manager; do not commit them to GitHub.

Open the dashboard from Kali:

```text
https://192.168.56.10
```

Accept the self-signed certificate warning only for this isolated lab. Sign in with the credentials printed by the installer.

## 4. Install the Linux endpoint + Suricata sensor

Install Ubuntu Server 24.04 LTS in a separate VM. Assign `192.168.56.20/24` to its host-only adapter. During package installation, temporarily use NAT if internet access is required.

Find the host-only interface name:

```bash
ip -br link
ip -br address
```

Copy `linux/install-linux-sensor.sh` to the Ubuntu endpoint. Run it with the Wazuh manager IP and the **host-only** interface name, for example:

```bash
chmod +x install-linux-sensor.sh
sudo ./install-linux-sensor.sh 192.168.56.10 enp0s8
```

Replace `enp0s8` with the actual interface name. The script installs the Wazuh agent and Suricata, adds the custom SYN-scan signature, configures Suricata to monitor that interface, and forwards `/var/log/suricata/eve.json` to Wazuh.

Create a lab-only SSH account and enable password authentication for the lab exercise:

```bash
sudo adduser soclab
sudo tee /etc/ssh/sshd_config.d/00-soc-lab.conf >/dev/null <<'SSH_CONFIG_END'
PasswordAuthentication yes
PermitRootLogin no
SSH_CONFIG_END
sudo sshd -t && sudo systemctl restart ssh
```

Choose a unique disposable password for `soclab` that is **not** present in `attack-simulations/passwords.txt`. Never reuse a real password.

Verify services and logs:

```bash
sudo systemctl status wazuh-agent --no-pager
sudo systemctl status suricata-lab --no-pager
sudo tail -n 5 /var/log/suricata/eve.json
```

## 5. Install the Windows endpoint

Install Windows 10/11 in another VM and assign `192.168.56.30/24` to its host-only adapter. Use an English Windows installation for the audit-policy command names in the script.

Copy `windows/prepare-windows.ps1` to the Windows VM. Open PowerShell **as Administrator** and run:

```powershell
Set-ExecutionPolicy -Scope Process Bypass -Force
.\prepare-windows.ps1
```

The script enables failed-logon auditing, creates a non-admin local test user named `soclab` (you choose its password), starts the SMB server, and opens TCP/445 only from `192.168.56.0/24` on the Private profile.

Install the Wazuh agent from the Wazuh dashboard's **Deploy new agent** workflow, selecting Windows and manager `192.168.56.10`. Use the package URL and PowerShell command displayed by the dashboard. Start the `WazuhSvc` service after installation.

Confirm the Windows agent appears as **Active** in Wazuh before simulating failed logons.

## 6. Add the custom Wazuh detection rules

Copy `config/wazuh/soc_lab_rules.xml` to the SIEM VM:

```bash
sudo cp soc_lab_rules.xml /var/ossec/etc/rules/soc_lab_rules.xml
sudo /var/ossec/bin/wazuh-analysisd -t
sudo systemctl restart wazuh-manager
sudo systemctl status wazuh-manager --no-pager
```

Rule IDs in this project:

| Rule ID | Purpose | MITRE ATT&CK |
|---:|---|---|
| `100100` | 5 SSH authentication failures from the same source in 60 seconds | T1110.001 |
| `100110` | 5 Windows 4625 logon failures from the same source IP in 120 seconds | T1110.001 |
| `100120` | Suricata local TCP SYN scan signature | T1046 |

The SSH rule is based on Wazuh's built-in SSH failed-authentication rule `5716`. The Windows rule is based on Wazuh's built-in rule `60122` for failed logons / Event ID 4625. Individual base alerts should appear before the threshold rule fires.

## 7. Run the controlled attack simulations from Kali

Install the Kali tools if needed:

```bash
sudo apt update
sudo apt install -y nmap hydra smbclient
```

### Scenario A — Nmap TCP SYN scan

Run only against the Ubuntu lab endpoint:

```bash
chmod +x attack-simulations/*.sh
./attack-simulations/run-nmap-scan.sh 192.168.56.20
```

The script rejects target addresses outside `192.168.56.0/24`. Suricata should emit the signature `LAB Nmap-like TCP SYN scan detected`; Wazuh should create rule `100120`.

### Scenario B — SSH password guessing (Hydra)

Make sure the Ubuntu endpoint's `soclab` account exists and that its real disposable password is not in the small test dictionary. Then run:

```bash
./attack-simulations/run-ssh-guessing.sh 192.168.56.20
```

The script makes a small, rate-limited set of attempts against the lab SSH service. It does not use a large wordlist and must not be pointed at any non-lab address.

Expected evidence: Ubuntu `/var/log/auth.log`, Wazuh base SSH failure events (normally rule `5716`), followed by custom threshold rule `100100`.

### Scenario C — Windows failed SMB logons

Ensure the Windows endpoint is powered on, its Wazuh agent is Active, and `soclab` exists. Run:

```bash
./attack-simulations/run-windows-failures.sh 192.168.56.30
```

This sends six deliberately incorrect SMB authentication attempts. The expected Windows evidence is Security Event ID `4625`; Wazuh should parse base rule `60122` and then custom threshold rule `100110` if the events share the same source IP and occur within the configured window.

## 8. Validate the detections

In the Wazuh dashboard, open **Threat hunting / Security events** (menu names can vary slightly by release) and filter for:

```text
rule.id: 100100
rule.id: 100110
rule.id: 100120
```

You can also inspect alerts on the SIEM VM:

```bash
sudo grep -E '"id":"100(100|110|120)"' /var/ossec/logs/alerts/alerts.json | tail -n 20
```

If a rule does not fire, first verify raw telemetry:

- SSH: `sudo tail -f /var/log/auth.log` on Ubuntu.
- Suricata: `sudo jq -c 'select(.event_type == "alert")' /var/log/suricata/eve.json | tail`.
- Windows: Event Viewer → Windows Logs → Security → filter for Event ID `4625`.
- Agent status: Wazuh dashboard → Agents.

Do not claim a detection works until its evidence is visible in the SIEM. Record the event timestamps, source IP, target, username (where present), rule ID, and raw evidence.

## 9. Dashboard and portfolio evidence

Create a Wazuh dashboard with these panels/queries:

- Alerts by severity (`rule.level`).
- Events over time (`timestamp`).
- Alerts by endpoint (`agent.name`).
- SSH failures (`rule.id: 5716 OR rule.id: 100100`).
- Windows failed logons (`data.win.system.eventID: 4625 OR rule.id: 100110`).
- Suricata scan alerts (`rule.id: 100120`).
- MITRE techniques (`rule.mitre.id`).

Capture screenshots of the architecture, agent inventory, each custom alert, and dashboard. Use real screenshots from your lab; never fabricate event counts or alert results.

## 10. Repository checklist

- [ ] Wazuh server installed and dashboard accessible.
- [ ] Ubuntu Wazuh agent is Active.
- [ ] Windows Wazuh agent is Active.
- [ ] Suricata EVE JSON events reach Wazuh.
- [ ] Rule `100120` detects the controlled Nmap-like scan.
- [ ] Rule `100100` detects repeated SSH failures.
- [ ] Rule `100110` detects repeated Windows logon failures.
- [ ] Three incident reports completed with raw evidence.
- [ ] Dashboard screenshots added.
- [ ] README includes architecture, setup, detection logic, results, limitations, and lessons learned.

## 11. MITRE ATT&CK references

- T1046 — Network Service Discovery: https://attack.mitre.org/techniques/T1046/
- T1110.001 — Password Guessing: https://attack.mitre.org/techniques/T1110/001/

## Important limitations

- The Suricata signature is a simple lab heuristic for a burst of TCP SYN packets. It is not proof that Nmap was used and may also match other port-scanning tools or noisy connection bursts.
- T1110.001 is appropriate for repeated deliberate password guesses. If the test behavior changes (for example, password spraying across many accounts), reassess the ATT&CK mapping.
- A failed-login event alone does not prove malicious intent. Correlate source, time window, affected account, and surrounding activity before assigning severity.
- This starter kit provides rules and scripts, not fabricated detections. Validate every rule in your own environment and tune thresholds based on observed telemetry.
