# MikroTik CHR SNMP Monitoring Connectivity Troubleshooting Report

## SUMMARY

1.  A MikroTik Cloud Hosted Router (CHR), hosted on a PNETLab virtual
    machine, was configured for SNMP monitoring by a Zabbix server.
2.  Zabbix sent SNMP polling requests to the CHR at `192.168.15.12`, but
    the monitoring checks timed out and no SNMP response was observed in
    the packet capture.
3.  The CHR had an SNMP community configured for the Zabbix server
    (`192.168.15.10`) and another LAN host (`192.168.15.8`).
4.  RouterOS firewall rules permitted inbound UDP/161 traffic from the
    `192.168.15.0/24` network. An additional outbound rule had been
    created for UDP/162 traps.
5.  Inspection of `/snmp print` revealed that the SNMP service itself
    was disabled, despite the community and firewall configuration being
    present.
6.  SNMP was enabled with `/snmp set enabled=yes`. This resolved the
    issue and allowed SNMP monitoring to operate.

## 1. PROBLEM DESCRIPTION

#### ZABBIX SERVER --- Ubuntu Linux (`192.168.15.10`)

``` bash
# Manual SNMP polling test
snmpwalk -v2c -c zabbixsrv 192.168.15.12

# The command produced no SNMP output while the service was disabled.
# Zabbix monitoring of the CHR also reported timeouts.
```

#### MIKROTIK CHR --- RouterOS (`192.168.15.12`)

``` routeros
# Display configured firewall rules and counters
/ip firewall filter print stats

# Display configured SNMP communities
/snmp community print
```

The relevant community configuration was:

``` text
NAME       ADDRESSES
public     ::/0
zabbixsrv  192.168.15.10/32
           192.168.15.8/32
```

The `zabbixsrv` community was configured to permit SNMP access from the
Zabbix server and the additional LAN host. However, the SNMP agent was
not enabled.

## 2. TROUBLESHOOTING METHODOLOGY

#### ZABBIX SERVER --- Ubuntu Linux (`192.168.15.10`)

``` bash
# Capture SNMP traffic between the Zabbix server and the CHR
sudo tcpdump -ni enp0s3 'host 192.168.15.12 and udp port 161'

# Test SNMP polling using the configured community
snmpwalk -v2c -c zabbixsrv 192.168.15.12

```

The packet capture showed outgoing SNMP GetBulk requests from
`192.168.15.10` to `192.168.15.12` on UDP port 161. No corresponding
response packets were visible in the captured traffic during the failing
checks.

The Zabbix server log also contained intermittent agent-check errors for
the separate host named `PNETLab server`. Those messages concerned
Zabbix agent checks and were not evidence of the CHR's SNMP failure.

#### MIKROTIK CHR --- RouterOS (`192.168.15.12`)

``` routeros
# Display firewall rules and packet counters
/ip firewall filter print stats

# Display the complete firewall filter configuration
/ip firewall filter print

# Display SNMP service status and configuration
/snmp print

# Display SNMP community configuration in detail
/snmp community print detail

# Inspect UDP/161 traffic arriving at the CHR interface
/tool sniffer quick interface=ether1 ip-protocol=udp port=161
```

The firewall configuration included the following rules:

``` routeros
/ip firewall filter
add chain=input action=accept protocol=udp \
    src-address=192.168.15.0/24 dst-port=161 \
    comment="Inbound Allow Zabbix Srv 2"

add chain=output action=accept protocol=udp \
    src-address=192.168.15.12 dst-port=162 \
    comment="Outbound Allow Zabbix Srv 2"
```

The inbound rule permitted SNMP polling requests from the local subnet.
The outbound UDP/162 rule was intended for SNMP traps; it was not
required for ordinary SNMP polling responses, which return from the
CHR's UDP/161 service to the client's ephemeral source port.

The decisive diagnostic command was:

``` routeros
/snmp print
```

It showed that the SNMP service was disabled. Therefore, the presence of
an SNMP community and an input firewall rule did not mean that the SNMP
agent was active.

## 3. SOLUTION

#### MIKROTIK CHR --- RouterOS (`192.168.15.12`)

``` routeros
# Enable the SNMP agent
/snmp set enabled=yes

# Confirm the SNMP service configuration
/snmp print
```

Enabling the SNMP service activated the CHR's SNMP agent. The existing
community configuration could then be used to authenticate SNMPv2c
requests from permitted source addresses.

#### ZABBIX SERVER --- Ubuntu Linux (`192.168.15.10`)

``` bash
# Poll the CHR using SNMPv2c and the configured community
snmpwalk -v2c -c zabbixsrv 192.168.15.12
```

No additional firewall modification was necessary to resolve the
reported issue.

## 4. VERIFICATION

#### ZABBIX SERVER --- Ubuntu Linux (`192.168.15.10`)

``` bash
# Verify that the CHR responds to an SNMP walk
snmpwalk -v2c -c zabbixsrv 192.168.15.12

# Alternatively, query the system description OID
snmpget -v2c -c zabbixsrv \
  192.168.15.12 1.3.6.1.2.1.1.1.0

# Observe SNMP requests and responses on the network interface
sudo tcpdump -ni enp0s3 -vvv \
  'host 192.168.15.12 and udp'
```

Successful SNMP polling after enabling the service confirmed that the
CHR was responding to requests. The Zabbix monitoring timeout was
resolved.

#### MIKROTIK CHR --- RouterOS (`192.168.15.12`)

``` routeros
# Confirm that SNMP is enabled
/snmp print

# Review the SNMP community and its permitted source addresses
/snmp community print detail

# Review firewall rules and their counters
/ip firewall filter print stats
```

## 5. ROOT CAUSE AND TECHNICAL ASSESSMENT

The root cause was that the SNMP service on the MikroTik CHR was
disabled.

The initial configuration addressed two separate aspects of SNMP access:

-   **Firewall policy:** The input filter rule allowed UDP traffic
    destined for port 161 from the `192.168.15.0/24` subnet.
-   **SNMP community:** The `zabbixsrv` community defined the SNMPv2c
    community string and restricted permitted polling sources to
    `192.168.15.10` and `192.168.15.8`.

Neither configuration starts the SNMP agent. The service must also be
explicitly enabled through:

``` routeros
/snmp set enabled=yes
```

While the service was disabled, the Zabbix server continued transmitting
SNMP GetBulk requests to `192.168.15.12:161`, but no SNMP responses were
returned. This was consistent with the observed packet capture and the
Zabbix timeout symptoms.

The outbound UDP/162 firewall rule was not the cause of the problem and
was not required for standard polling. UDP/162 is conventionally used by
SNMP managers to receive traps; ordinary polling responses are sent from
the agent's UDP/161 port back to the source port used by the manager.

The incident demonstrates that SNMP troubleshooting must distinguish
between network reachability, firewall permission, community access
control, and the operational state of the SNMP agent. A configured
community does not prove that the service is enabled.

**Security consideration:** The default `public` community was also
present in the configuration and had a broad IPv6 address restriction
(`::/0`). If it is not required, it should be removed or restricted.
SNMPv2c community strings are transmitted without encryption; SNMPv3
should be considered where stronger authentication and privacy are
required.
