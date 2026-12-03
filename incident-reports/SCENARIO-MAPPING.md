# Scenario-to-MITRE Mapping

| Scenario | Observable behavior | ATT&CK technique | Evidence to retain |
|---|---|---|---|
| Nmap-style TCP SYN scan | One source sends a burst of SYN packets to multiple target ports | [T1046 — Network Service Discovery](https://attack.mitre.org/techniques/T1046/) | Suricata EVE JSON alert, source/destination IP, ports, timestamp, Wazuh rule 100120 |
| SSH password guessing | Repeated failed SSH authentication attempts against one lab account | [T1110.001 — Password Guessing](https://attack.mitre.org/techniques/T1110/001/) | `/var/log/auth.log`, source IP, username, Wazuh base rule and rule 100100 |
| Windows password guessing | Repeated failed remote SMB logons against the lab test account | [T1110.001 — Password Guessing](https://attack.mitre.org/techniques/T1110/001/) | Windows Security Event 4625, source IP, target username, Wazuh rule 60122 and rule 100110 |

Mapping is based on observed behavior. Change the technique if the simulated behavior changes.
