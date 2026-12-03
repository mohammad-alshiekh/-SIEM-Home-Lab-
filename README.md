<div align="center">

# SIEM Home Lab
### Threat Detection · Security Monitoring · Incident Investigation

<p>
  <img src="https://img.shields.io/badge/Project-SOC%20Home%20Lab-2563eb?style=for-the-badge" alt="SOC Home Lab project badge" />
  <img src="https://img.shields.io/badge/Status-In%20Progress-f59e0b?style=for-the-badge" alt="Project status: in progress" />
  <img src="https://img.shields.io/badge/SIEM-Wazuh-4f46e5?style=for-the-badge" alt="Wazuh SIEM" />
  <img src="https://img.shields.io/badge/IDS-Suricata-e11d48?style=for-the-badge" alt="Suricata IDS" />
</p>

<p>
  A practical, isolated Security Operations Center (SOC) lab for collecting endpoint and network telemetry, engineering detections, investigating alerts, and mapping observed activity to MITRE ATT&amp;CK.
</p>

</div>

---

> **Project status:** This repository is a reproducible lab starter kit. Detection rules and simulation scripts are provided, but a detection must not be described as successfully validated until its event is visible in your own Wazuh environment and the evidence has been documented.

## Table of contents

- [Overview](#overview)
- [Objectives](#objectives)
- [Lab architecture](#lab-architecture)
- [Technology stack](#technology-stack)
- [Hardware and resource plan](#hardware-and-resource-plan)
- [Network design](#network-design)
- [Detection coverage](#detection-coverage)
- [Repository structure](#repository-structure)
- [Prerequisites](#prerequisites)
- [Deployment guide](#deployment-guide)
- [Controlled attack simulations](#controlled-attack-simulations)
- [Detection validation](#detection-validation)
- [Incident investigation workflow](#incident-investigation-workflow)
- [Evidence and dashboard](#evidence-and-dashboard)
- [Security boundaries](#security-boundaries)
- [Known limitations](#known-limitations)
- [Project completion checklist](#project-completion-checklist)
- [References](#references)

## Overview

This project builds a small virtual enterprise environment monitored by **Wazuh SIEM**. A Windows endpoint and an Ubuntu endpoint generate security telemetry. **Suricata** monitors network traffic on the Ubuntu endpoint, while a Kali Linux system is used to generate controlled activity against the lab targets.

The goal is to practice the core workflow of a junior SOC analyst:

1. Collect and centralize endpoint and network events.
2. Identify suspicious behavior through detections and correlation rules.
3. Triage alerts and distinguish observations from assumptions.
4. Investigate the underlying logs and construct an event timeline.
5. Map confirmed behavior to MITRE ATT&CK.
6. Recommend proportionate containment and hardening actions.
7. Document the investigation so another analyst can reproduce it.

All simulations are intended for systems owned and controlled by the project author inside an isolated VirtualBox network.

## Objectives

By completing and validating the lab, the project aims to demonstrate practical experience with:

- Deploying and administering a Wazuh all-in-one SIEM environment.
- Enrolling and monitoring Windows and Linux endpoints.
- Collecting Windows Security events and Linux authentication logs.
- Ingesting Suricata EVE JSON events into Wazuh.
- Writing and testing custom Wazuh XML detection rules.
- Detecting network reconnaissance and repeated authentication failures.
- Performing alert triage, evidence collection, and incident documentation.
- Using MITRE ATT&CK to describe observed adversary behavior.

## Lab architecture

```mermaid
flowchart TB
    subgraph HOST[Physical host — 16 GB RAM · AMD Ryzen 7 5800-series]
        subgraph VNET[VirtualBox Host-only Network — 192.168.56.0/24]
            KALI[Kali Linux attacker\nHost OS or optional VM\n192.168.56.1]
            WAZUH[Wazuh all-in-one server\nManager · Indexer · Dashboard\n192.168.56.10]
            UBUNTU[Ubuntu endpoint\nWazuh Agent + Suricata\n192.168.56.20]
            WINDOWS[Windows endpoint\nWazuh Agent + Security Logs\n192.168.56.30]
        end
    end

    UBUNTU -->|Agent telemetry + Suricata EVE JSON| WAZUH
    WINDOWS -->|Windows Security events| WAZUH
    KALI -->|Controlled Nmap / SSH tests| UBUNTU
    KALI -->|Controlled SMB logon failures| WINDOWS
```

### Telemetry flow

| Source | Collected telemetry | Destination |
|---|---|---|
| Ubuntu | SSH authentication events and system logs | Wazuh Agent → Wazuh Server |
| Ubuntu + Suricata | Network IDS alerts in `eve.json` | Wazuh Agent → Wazuh Server |
| Windows | Security log events, including failed logons (Event ID `4625`) | Wazuh Agent → Wazuh Server |
| Kali Linux | Controlled test activity | Ubuntu / Windows lab endpoints |

## Technology stack

| Technology | Role in this project |
|---|---|
| [Wazuh](https://wazuh.com/) | SIEM, endpoint monitoring, alert management, and dashboards |
| [Suricata](https://suricata.io/) | Network intrusion detection and EVE JSON telemetry |
| [Kali Linux](https://www.kali.org/) | Controlled adversary simulation environment |
| [Ubuntu Server](https://ubuntu.com/server) | SIEM host and monitored Linux endpoint |
| Windows 10/11 | Monitored Windows endpoint and Security event source |
| [VirtualBox](https://www.virtualbox.org/) | Virtual machines and isolated host-only networking |
| [Nmap](https://nmap.org/) | Controlled network reconnaissance simulation |
| [Hydra](https://github.com/vanhauser-thc/thc-hydra) | Small, controlled SSH password-guessing simulation |
| `smbclient` | Controlled failed SMB authentication attempts |
| [MITRE ATT&CK](https://attack.mitre.org/) | Common language for describing observed techniques |

## Hardware and resource plan

**Available host hardware:** 16 GB RAM · AMD Ryzen 7 5800-series CPU.

Wazuh's current quickstart guidance lists **4 vCPU, 8 GiB RAM, and 50 GB storage** as the recommended baseline for a small 1–25 agent deployment. The allocation below gives the SIEM the recommended baseline while keeping endpoint VMs lightweight.

| System | Operating system | RAM | vCPU | Disk | Planned address |
|---|---|---:|---:|---:|---|
| SIEM | Ubuntu Server 24.04 LTS | 8 GB | 4 | 80 GB | `192.168.56.10` |
| Linux endpoint + IDS | Ubuntu Server 24.04 LTS | 2 GB | 1 | 25 GB | `192.168.56.20` |
| Windows endpoint | Windows 10/11 | 3 GB | 2 | 50 GB | `192.168.56.30` |
| Attacker | Existing Kali host (preferred) | Uses host RAM | — | Existing install | Host-only host address, commonly `192.168.56.1` |

**Memory note:** Do not run every VM simultaneously on a 16 GB host. Keep Wazuh running and power on only the endpoint needed for the current scenario. Close memory-intensive applications. If performance is still poor, shut down the Windows VM while testing Linux, and vice versa. Running Kali as a VM will require an even more conservative schedule.

## Network design

Use a **VirtualBox Host-only Network** for the lab. Do not use bridged networking.

| Setting | Value |
|---|---|
| Network | `192.168.56.0/24` |
| Host-only host interface | Commonly `192.168.56.1` |
| Wazuh server | `192.168.56.10/24` |
| Ubuntu endpoint | `192.168.56.20/24` |
| Windows endpoint | `192.168.56.30/24` |
| DHCP | Optional; static addresses are recommended |

During initial operating-system installation and package setup, a temporary NAT adapter may be used for updates. **Disable or remove NAT before running any attack simulation.** Verify that all test traffic is confined to the host-only network.

From Kali, check the interface and routes:

```bash
ip -br address
ip route
ping -c 2 192.168.56.10
ping -c 2 192.168.56.20
```

The scripts in `attack-simulations/` contain a target subnet check for `192.168.56.0/24`. If your host-only subnet differs, update the network configuration and the target guards deliberately and consistently. Do not remove the safety check or point these scripts at public or third-party systems.

## Detection coverage

The starter kit includes three detection scenarios. The MITRE mappings describe the behavior being simulated; validate that the telemetry and rule logic match what actually occurred before treating an alert as confirmed.

| ID | Scenario | Primary telemetry | Custom rule | MITRE ATT&CK |
|---|---|---|---:|---|
| `SOC-001` | TCP SYN scan / network service discovery | Suricata EVE JSON alert | `100120` | [T1046 — Network Service Discovery](https://attack.mitre.org/techniques/T1046/) |
| `SOC-002` | Repeated SSH password guesses | Ubuntu `/var/log/auth.log` | `100100` | [T1110.001 — Password Guessing](https://attack.mitre.org/techniques/T1110/001/) |
| `SOC-003` | Repeated failed Windows SMB logons | Windows Security Event `4625` | `100110` | [T1110.001 — Password Guessing](https://attack.mitre.org/techniques/T1110/001/) |

### Custom detection logic

| Wazuh rule | Logic | Expected severity level | Parent / source |
|---:|---|---:|---|
| `100100` | Five SSH failed-authentication events from the same source IP within 60 seconds | 12 | Wazuh SSH failure rule `5716` |
| `100110` | Five Windows failed-logon events from the same source IP within 120 seconds | 12 | Wazuh Windows rule `60122` for Event ID `4625` |
| `100120` | Suricata JSON alert with signature `LAB Nmap-like TCP SYN scan detected` | 10 | Suricata local signature `sid:1000001` |

The custom rules are in [`config/wazuh/soc_lab_rules.xml`](config/wazuh/soc_lab_rules.xml). The Suricata signature is in [`config/suricata/local.rules`](config/suricata/local.rules). Wazuh's frequency/timeframe and same-source / same-field rule behavior is documented in its [rules syntax reference](https://documentation.wazuh.com/current/user-manual/ruleset/ruleset-xml-syntax/rules.html).

## Repository structure

```text
SIEM-Home-Lab/
├── README.md
├── .gitignore
│
├── setup/
│   └── install-wazuh-server.sh
│
├── linux/
│   └── install-linux-sensor.sh
│
├── windows/
│   └── prepare-windows.ps1
│
├── config/
│   ├── wazuh/
│   │   └── soc_lab_rules.xml
│   └── suricata/
│       └── local.rules
│
├── attack-simulations/
│   ├── passwords.txt
│   ├── run-nmap-scan.sh
│   ├── run-ssh-guessing.sh
│   └── run-windows-failures.sh
│
└── incident-reports/
    ├── INCIDENT-REPORT-TEMPLATE.md
    └── SCENARIO-MAPPING.md
```

## Prerequisites

- A 64-bit host with VirtualBox installed and hardware virtualization enabled.
- Ubuntu Server 24.04 LTS installation media for the SIEM and Linux endpoint.
- A Windows 10/11 VM for the endpoint scenario.
- Kali Linux with `nmap`, `hydra`, and `smbclient` available.
- A VirtualBox Host-only Network configured as described above.
- Administrative access to the VMs for agent, audit, firewall, and sensor configuration.

Install the Kali tools if they are not already available:

```bash
sudo apt update
sudo apt install -y nmap hydra smbclient
```

## Deployment guide

Complete the following steps in order. Use disposable lab credentials and take VM snapshots before changing system configuration.

### 1. Create the VirtualBox network and VMs

1. Create a Host-only Network with the `192.168.56.0/24` subnet.
2. Create the SIEM VM, Ubuntu endpoint VM, and Windows endpoint VM.
3. Assign the resources from the [hardware plan](#hardware-and-resource-plan).
4. Attach the VMs to the Host-only Network and assign the planned static IP addresses.
5. Use temporary NAT only when required to install updates or packages; disable it before simulations.

### 2. Install the Wazuh all-in-one server

Install Ubuntu Server 24.04 LTS on the SIEM VM and configure its host-only address as `192.168.56.10`.

Copy [`setup/install-wazuh-server.sh`](setup/install-wazuh-server.sh) to the SIEM VM, then run:

```bash
chmod +x install-wazuh-server.sh
sudo ./install-wazuh-server.sh
```

The script downloads the Wazuh 4.14 installation assistant and performs an all-in-one installation. Save the generated credentials in a password manager. **Never commit credentials to this repository.**

Open the dashboard from Kali or the host browser:

```text
https://192.168.56.10
```

For this isolated lab, the browser may show a self-signed certificate warning. Confirm that the address is your own lab SIEM before proceeding.

### 3. Install the Ubuntu agent and Suricata sensor

Install Ubuntu Server 24.04 LTS on the Linux endpoint and configure `192.168.56.20/24` on its host-only interface.

Identify the interface name:

```bash
ip -br link
ip -br address
```

Copy [`linux/install-linux-sensor.sh`](linux/install-linux-sensor.sh) to the endpoint. Replace the example interface name with the actual host-only interface:

```bash
chmod +x install-linux-sensor.sh
sudo ./install-linux-sensor.sh 192.168.56.10 enp0s8
```

The script installs the Wazuh agent and Suricata, adds the local SYN-burst signature, configures Suricata to monitor the selected interface, and configures the Wazuh agent to read `/var/log/suricata/eve.json` as JSON.

Create a disposable SSH test account on Ubuntu:

```bash
sudo adduser soclab

sudo tee /etc/ssh/sshd_config.d/00-soc-lab.conf >/dev/null <<'SSH_CONFIG_END'
PasswordAuthentication yes
PermitRootLogin no
SSH_CONFIG_END

sudo sshd -t && sudo systemctl restart ssh
```

Use a unique temporary password that is **not** present in `attack-simulations/passwords.txt`. Never reuse a personal or production password.

Verify the services:

```bash
sudo systemctl status wazuh-agent --no-pager
sudo systemctl status suricata-lab --no-pager
sudo tail -n 5 /var/log/suricata/eve.json
```

### 4. Prepare the Windows endpoint

Install Windows 10/11 on the Windows VM and configure `192.168.56.30/24` on its host-only adapter.

Copy [`windows/prepare-windows.ps1`](windows/prepare-windows.ps1) to the VM. Open PowerShell **as Administrator** and run:

```powershell
Set-ExecutionPolicy -Scope Process Bypass -Force
.\prepare-windows.ps1
```

The script enables failed-logon auditing, creates or updates a non-administrator local account named `soclab`, starts the SMB server, and creates a firewall rule for TCP/445 restricted to `192.168.56.0/24` on the Private profile.

Check the host-only adapter's network profile:

```powershell
Get-NetConnectionProfile | Format-Table InterfaceAlias, NetworkCategory, IPv4Connectivity
```

If the host-only adapter is not classified as Private, identify its interface alias and change only that adapter:

```powershell
Set-NetConnectionProfile -InterfaceAlias "Ethernet" -NetworkCategory Private
```

Replace `Ethernet` with the correct interface alias. Do not apply this change to an untrusted physical network.

Install the Wazuh Windows agent using the **Deploy new agent** workflow in the Wazuh dashboard. Select Windows and use `192.168.56.10` as the manager address. Run the generated command from the dashboard, then verify the agent is active. The expected Windows evidence for the failed remote logons is Security Event ID `4625`.

### 5. Load the custom Wazuh rules

Copy [`config/wazuh/soc_lab_rules.xml`](config/wazuh/soc_lab_rules.xml) to the SIEM VM, then run:

```bash
sudo cp soc_lab_rules.xml /var/ossec/etc/rules/soc_lab_rules.xml
sudo /var/ossec/bin/wazuh-analysisd -t
sudo systemctl restart wazuh-manager
sudo systemctl status wazuh-manager --no-pager
```

Confirm that the configuration test succeeds before running simulations.

## Controlled attack simulations

> **Safety requirement:** Run these scripts only from Kali against your own test VMs on the isolated `192.168.56.0/24` network. The scripts include a subnet guard as a basic safety check. Never test public IPs, employer systems, school networks, or third-party infrastructure.

Make the scripts executable on Kali:

```bash
chmod +x attack-simulations/*.sh
```

### Scenario A — TCP SYN scan

Target: Ubuntu endpoint (`192.168.56.20`).

```bash
./attack-simulations/run-nmap-scan.sh 192.168.56.20
```

The script runs a small SYN scan over TCP ports 1–200. Suricata should record a matching local signature when the traffic meets its SYN-burst threshold. Wazuh should then ingest the EVE JSON event and match custom rule `100120`.

### Scenario B — SSH password guessing

Prerequisites:

- Ubuntu endpoint is running and reachable.
- SSH is enabled and the disposable `soclab` account exists.
- The account's actual password is not in `attack-simulations/passwords.txt`.
- The Wazuh agent is active and Ubuntu authentication events are reaching the manager.

Run:

```bash
./attack-simulations/run-ssh-guessing.sh 192.168.56.20
```

The script sends a small set of test guesses using Hydra. Review `/var/log/auth.log`, the Wazuh SSH failure events (commonly rule `5716`), and the custom threshold rule `100100`.

### Scenario C — Windows failed SMB logons

Prerequisites:

- Windows endpoint is running and its Wazuh agent is active.
- The local `soclab` account exists.
- The host-only network profile is Private and the restricted TCP/445 firewall rule is active.

Run:

```bash
./attack-simulations/run-windows-failures.sh 192.168.56.30
```

The script sends six intentionally incorrect SMB authentication attempts. Review Windows Security Event ID `4625`, the corresponding Wazuh base event (commonly rule `60122`), and custom rule `100110`.

## Detection validation

Do not mark a scenario as complete based on a script finishing. Confirm each stage of the telemetry pipeline:

1. The simulation ran against the intended lab endpoint.
2. The source endpoint generated the expected raw event.
3. The Wazuh agent collected and forwarded the event.
4. The Wazuh manager parsed the event and matched the expected rule.
5. The resulting alert contains enough fields to investigate the activity.

In Wazuh Threat Hunting / Security Events, search for these rule IDs:

```text
rule.id: 100100
rule.id: 100110
rule.id: 100120
```

You can also inspect the manager's alert file:

```bash
sudo grep -E '"id":"100(100|110|120)"' \
  /var/ossec/logs/alerts/alerts.json | tail -n 20
```

### Troubleshooting evidence sources

| Scenario | Verify at the source | What to confirm |
|---|---|---|
| Network scan | `sudo jq -c 'select(.event_type == "alert")' /var/log/suricata/eve.json` on Ubuntu | Local signature, source IP, destination IP, timestamp |
| SSH password guessing | `sudo tail -f /var/log/auth.log` on Ubuntu | Failed login records, username, source IP, timestamp |
| Windows failed logons | Event Viewer → Windows Logs → Security; filter Event ID `4625` | Target account, logon type, source address when available, timestamp |
| Agent connectivity | Wazuh Dashboard → Agents | Endpoint is shown as **Active** |

If raw events exist but no custom alert appears, inspect the decoded event fields and parent rule IDs before changing the detection. Tune rules based on observed data, document the change, and repeat the test.

## Incident investigation workflow

Use the template in [`incident-reports/INCIDENT-REPORT-TEMPLATE.md`](incident-reports/INCIDENT-REPORT-TEMPLATE.md) for every scenario. Assign the following incident identifiers:

| Incident | Scenario | Report file to create |
|---|---|---|
| `SOC-001` | Network reconnaissance | `incident-reports/SOC-001-Network-Reconnaissance.md` |
| `SOC-002` | SSH password guessing | `incident-reports/SOC-002-SSH-Password-Guessing.md` |
| `SOC-003` | Windows failed SMB logons | `incident-reports/SOC-003-Windows-Authentication-Failures.md` |

Each report should include:

- Incident summary and classification.
- Affected asset, source IP, destination IP, and relevant timestamps.
- Alert name, Wazuh rule ID, and severity assessment.
- Sanitized raw log evidence and a chronological event timeline.
- MITRE ATT&CK tactic and technique, with a justification based on observed behavior.
- Investigation findings, including whether any authentication succeeded.
- Containment actions, recommendations, and lessons learned.
- A clear conclusion: confirmed activity, suspicious but unconfirmed, or benign.

A failed login or a scan alert alone does not prove compromise. State what the evidence proves, what it does not prove, and what additional telemetry would be needed.

## Evidence and dashboard

Create a Wazuh dashboard that helps an analyst answer: **what happened, when did it happen, which endpoint was involved, and what evidence supports the alert?**

Recommended visualizations:

- Alerts over time.
- Alert counts by severity.
- Events by agent / endpoint.
- SSH authentication failures.
- Windows failed logons (`4625`).
- Suricata network alerts.
- Alerts grouped by MITRE ATT&CK technique.

Suggested search filters include:

```text
rule.id: 100100
rule.id: 100110
rule.id: 100120
```

Add a `screenshots/` directory when real evidence is available. Recommended captures:

1. Lab network / architecture.
2. Wazuh agent inventory showing both endpoints as Active.
3. Each custom detection alert with its rule ID and event details.
4. Dashboard overview after running the simulations.
5. A sanitized excerpt of the source event or incident timeline.

**Use authentic screenshots and sanitized log excerpts from your own environment. Do not invent event counts, alert outcomes, or investigation results.** Remove credentials, tokens, personal data, and unrelated IP addresses before publishing evidence.

## Security boundaries

- Keep the lab on a VirtualBox Host-only Network.
- Do not use bridged networking for attack simulations.
- Disable temporary NAT adapters before testing.
- Run simulations only against the lab IP addresses and disposable accounts you control.
- Do not reuse personal, school, work, or production passwords.
- Do not publish Wazuh credentials, private keys, VM exports, or unsanitized logs.
- Review every command before running it with elevated privileges.
- Take VM snapshots before changing SSH, audit, firewall, or SIEM configuration.

## Known limitations

- The Suricata signature is a simple SYN-burst heuristic. It identifies a pattern consistent with reconnaissance; it does **not** prove that Nmap was used. Other tools or connection bursts may match it.
- The SSH and Windows rules depend on the expected base rules and decoded fields in the installed Wazuh ruleset. Confirm the parent alert and event fields in your own version before relying on the threshold rule.
- The Windows scenario uses SMB authentication failures. Event ID `4625` should be confirmed on the Windows endpoint; the source IP may be absent in some authentication contexts.
- Thresholds are training defaults, not production recommendations. Tune them using a known-good baseline and document false-positive considerations.
- The scripts are convenience helpers, not hardened deployment automation. Review them before use and adapt only for the isolated lab.
- A successful lab demonstration does not establish production readiness or guarantee detection of all variants of these techniques.

## Project completion checklist

- [ ] Host-only network is configured and verified.
- [ ] Wazuh dashboard is accessible.
- [ ] Ubuntu Wazuh agent is Active.
- [ ] Windows Wazuh agent is Active.
- [ ] Suricata is monitoring the Ubuntu host-only interface.
- [ ] Suricata EVE JSON events reach Wazuh.
- [ ] Custom rule `100120` detects the controlled SYN-burst scenario.
- [ ] Custom rule `100100` detects repeated SSH failures.
- [ ] Custom rule `100110` detects repeated Windows logon failures.
- [ ] Three incident reports include real, sanitized evidence.
- [ ] Dashboard screenshots are added.
- [ ] Detection logic, limitations, and tuning decisions are documented.
- [ ] README and repository are reviewed for secrets and sensitive data.

## References

- [Wazuh Quickstart — architecture and hardware requirements](https://documentation.wazuh.com/current/quickstart.html)
- [Wazuh — deploying agents on Linux endpoints](https://documentation.wazuh.com/current/installation-guide/wazuh-agent/wazuh-agent-package-linux.html)
- [Wazuh — ruleset XML syntax](https://documentation.wazuh.com/current/user-manual/ruleset/ruleset-xml-syntax/rules.html)
- [Wazuh — brute-force detection proof of concept](https://documentation.wazuh.com/current/proof-of-concept-guide/detect-brute-force-attack.html)
- [Wazuh Windows Security ruleset — Event ID 4625 rule](https://github.com/wazuh/wazuh-ruleset/blob/master/rules/0580-win-security_rules.xml)
- [Suricata — EVE JSON output](https://docs.suricata.io/en/latest/output/eve/eve-json-output.html)
- [MITRE ATT&CK T1046 — Network Service Discovery](https://attack.mitre.org/techniques/T1046/)
- [MITRE ATT&CK T1110.001 — Password Guessing](https://attack.mitre.org/techniques/T1110/001/)

---

<div align="center">

**Built as a hands-on Blue Team learning project.**  
Focus: visibility · detection engineering · investigation · evidence-based reporting

</div>
