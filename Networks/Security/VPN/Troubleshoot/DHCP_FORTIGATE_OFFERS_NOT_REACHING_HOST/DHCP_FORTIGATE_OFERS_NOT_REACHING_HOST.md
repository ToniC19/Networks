# DHCP OFFERS NOT REACHING THE HOST (Incorrect Interface Binding on the MikroTik DHCP Relay)

## SUMMARY

1. The host Linux_desktop was unable to obtain an IPv4 address via DHCP and fell back to a link-local (APIPA) address in the 169.254.0.0/16 range.
2. The interface states and IP addressing on both the MikroTik router and the FortiGate were verified and found to be correct for all interfaces in use.
3. Bidirectional connectivity between the MikroTik router and the FortiGate, including reachability of the relay agent address 172.16.128.49, was confirmed; a missing route on the FortiGate was therefore ruled out.
4. Packet captures showed DHCP DISCOVER messages arriving from the client and being relayed to the FortiGate, which responded with DHCP OFFER messages addressed to the relay agent.
5. No DHCP OFFER reached the client network; the relay agent was instead returning the offers on the FortiGate-facing link, and the relay configuration confirmed that it was bound to ether1 instead of the client-facing interface ether2.
6. The relay was reconfigured to use ether2, after which Linux_desktop received a DHCP OFFER and obtained the lease 172.16.128.52/28.

## 1. PROBLEM DESCRIPTION
Linux_desktop was unable to complete its IP configuration through DHCP and fell back to an APIPA address.

#### Linux_desktop
![dhcpcd output on Linux_desktop showing a DHCP lease solicitation followed by fallback to the IPv4LL address 169.254.204.130](image-2.png)

The interface states, the DHCP relay configuration on the MikroTik router, the DHCP configuration on the FortiGate, and the packet flow were inspected in order to determine the root cause.

## 2. TROUBLESHOOTING METHODOLOGY
### 2.1. INSPECTION OF THE INTERFACES
#### MIKROTIK
```RouterOS
[admin@CHR] > interface ethernet print
Flags: R - RUNNING
Columns: NAME, MTU, MAC-ADDRESS, ARP
#   NAME     MTU  MAC-ADDRESS        ARP
0 R ether1  1500  50:30:15:00:5F:00  enabled
1 R ether2  1500  50:30:15:00:5F:01  enabled
2   ether3  1500  50:30:15:00:5F:02  enabled
3   ether4  1500  50:30:15:00:5F:03  enabled

[admin@CHR] > ip address print
Columns: ADDRESS, NETWORK, INTERFACE, VRF
# ADDRESS           NETWORK        INTERFACE  VRF
0 172.16.128.49/28  172.16.128.48  ether2     main
1 172.16.128.66/30  172.16.128.64  ether1     main
```

#### FORTIGATE
```FortiOS
FGT-VM64-KVM-4TSHTX # get system interface physical
== [onboard]
        ==[port1]
                mode: dhcp
                ip: 192.168.15.11 255.255.255.0
                ipv6: ::/0
                status: up
                speed: 10000Mbps (Duplex: full)
                FEC: none
                FEC_cap: none
        ==[port2]
                mode: static
                ip: 172.16.128.65 255.255.255.252
                ipv6: ::/0
                status: up
                speed: 10000Mbps (Duplex: full)
                FEC: none
                FEC_cap: none
        ==[port3]
                mode: static
                ip: 0.0.0.0 0.0.0.0
                ipv6: ::/0
                status: down
                speed: n/a
                FEC: none
                FEC_cap: none

```
All interfaces in use were correctly configured and operational. The unused interface port3 is down and unconfigured. IP misconfiguration and interfaces in a down state were therefore ruled out as causes.

### 2.2. INSPECTION OF CONNECTIVITY
#### MIKROTIK
```RouterOS
[admin@CHR] > ping 172.16.128.65
  SEQ HOST                                     SIZE TTL TIME       STATUS
    0 172.16.128.65                              56 255 2ms614us
    1 172.16.128.65                              56 255 1ms451us
    2 172.16.128.65                              56 255 933us
    3 172.16.128.65                              56 255 943us
    sent=4 received=4 packet-loss=0% min-rtt=933us avg-rtt=1ms485us max-rtt=2ms614us

```

#### FORTIGATE
```FortiOS
FGT-VM64-KVM-4TSHTX # execute ping 172.16.128.66
PING 172.16.128.66 (172.16.128.66): 56 data bytes
64 bytes from 172.16.128.66: icmp_seq=0 ttl=64 time=1.3 ms
64 bytes from 172.16.128.66: icmp_seq=1 ttl=64 time=1.5 ms
64 bytes from 172.16.128.66: icmp_seq=2 ttl=64 time=1.1 ms
64 bytes from 172.16.128.66: icmp_seq=3 ttl=64 time=1.3 ms
64 bytes from 172.16.128.66: icmp_seq=4 ttl=64 time=1.3 ms

--- 172.16.128.66 ping statistics ---
5 packets transmitted, 5 packets received, 0% packet loss
round-trip min/avg/max = 1.1/1.3/1.5 ms

FGT-VM64-KVM-4TSHTX # execute ping 172.16.128.49
PING 172.16.128.49 (172.16.128.49): 56 data bytes
64 bytes from 172.16.128.49: icmp_seq=0 ttl=64 time=1.2 ms
64 bytes from 172.16.128.49: icmp_seq=1 ttl=64 time=1.1 ms
64 bytes from 172.16.128.49: icmp_seq=2 ttl=64 time=1.8 ms
64 bytes from 172.16.128.49: icmp_seq=3 ttl=64 time=1.1 ms
64 bytes from 172.16.128.49: icmp_seq=4 ttl=64 time=1.1 ms

--- 172.16.128.49 ping statistics ---
5 packets transmitted, 5 packets received, 0% packet loss
round-trip min/avg/max = 0.9/1.2/1.8 ms
```
As documented in the previous troubleshooting report, the FortiGate, acting as the DHCP server, requires a route to the address of the relay agent (172.16.128.49) in order to deliver DHCP OFFER messages. Since connectivity to 172.16.128.49 was fully established, a missing route was ruled out.
For further investigation, packets were captured on each device using the built-in tools.

### 2.3. PACKET CAPTURE ANALYSIS
#### MIKROTIK
```RouterOS
[admin@CHR] > tool sniffer quick interface=ether2 ip-protocol=udp port=67,68
Columns: INTERFACE, TIME, NUM, DIR, SRC-MAC, DST-MAC, SRC-ADDRESS
INTERFACE  TIME     NUM  DIR  SRC-MAC            DST-MAC            SRC-ADDRESS
ether2     7.913      1  <-   50:C0:32:00:5D:00  FF:FF:FF:FF:FF:FF  0.0.0.0:68 (bootpc)
ether2     71.585     2  <-   50:C0:32:00:5D:00  FF:FF:FF:FF:FF:FF  0.0.0.0:68 (bootpc)
ether2     135.97     3  <-   50:C0:32:00:5D:00  FF:FF:FF:FF:FF:FF  0.0.0.0:68 (bootpc)
ether2     199.794    4  <-   50:C0:32:00:5D:00  FF:FF:FF:FF:FF:FF  0.0.0.0:68 (bootpc)
ether2     263.457    5  <-   50:C0:32:00:5D:00  FF:FF:FF:FF:FF:FF  0.0.0.0:68 (bootpc)

```

#### FORTIGATE
```FortiOS
FGT-VM64-KVM-4TSHTX # diagnose sniffer packet port2 'port 67 or 68' 1
Using Original Sniffing Mode
interfaces=[port2/LAN1]
filters=[port 67 or 68]
2.549226 0.0.0.0.68 -> 255.255.255.255.67: udp 300
2.550148 172.16.128.66.67 -> 172.16.128.65.67: udp 300
2.550392 172.16.128.65.67 -> 172.16.128.49.67: udp 311
2.551293 172.16.128.49.67 -> 255.255.255.255.68: udp 311
2.551685 172.16.128.49.67 -> 255.255.255.255.68: udp 311
6.873773 0.0.0.0.68 -> 255.255.255.255.67: udp 300
6.873988 172.16.128.66.67 -> 172.16.128.65.67: udp 300
6.874189 172.16.128.65.67 -> 172.16.128.49.67: udp 311
9.298884 0.0.0.0.68 -> 255.255.255.255.67: udp 300
9.299039 172.16.128.66.67 -> 172.16.128.65.67: udp 300
9.299329 172.16.128.65.67 -> 172.16.128.49.67: udp 311

```
**Issue identified**: Only DHCP DISCOVER messages were observed on interface ether2 of the MikroTik router, indicating that DHCP OFFER messages were not being forwarded correctly to the client network.
Subsequent inspection of the packets on interface port2 of the FortiGate confirmed that the relay agent (172.16.128.49) was returning the offers toward the FortiGate-facing link instead of the client network, which suggested a misconfigured DHCP relay interface.

```RouterOS
[admin@CHR] > ip dhcp-relay print
Columns: NAME, INTERFACE, DHCP-SERVER, LOCAL-ADDRESS
# NAME       INTERFACE  DHCP-SERVER    LOCAL-ADDRESS
0 Fortigate  ether1     172.16.128.65  172.16.128.49
```
The command confirmed that the relay was bound to ether1, the interface facing the FortiGate, instead of ether2, the interface facing the client network.

## 3. SOLUTION
The interface in the DHCP relay configuration was changed to the correct client-facing interface (ether2) in order to prevent the incorrect forwarding.

#### MIKROTIK
```RouterOS
[admin@CHR] > ip dhcp-relay set Fortigate interface=ether2
```
## 4. VERIFICATION
The change allowed Linux_desktop to receive DHCP OFFER messages and complete its configuration, obtaining the lease 172.16.128.52/28 from the DHCP server 172.16.128.65.

#### LINUX_DESKTOP
![dhcpcd output on Linux_desktop showing an offer of 172.16.128.52 from 172.16.128.65, a lease of 604800 seconds, a route to 172.16.128.48/28 and a default route via 172.16.128.49](image-3.png)

## 5. ROOT CAUSE AND TECHNICAL ASSESSMENT

The failure was caused by an incorrect interface assignment in the DHCP relay configuration of the MikroTik router. The relay entry `Fortigate` was bound to ether1, the interface facing the FortiGate, instead of ether2, the interface facing the client network (172.16.128.48/28).

The remainder of the infrastructure operated correctly. The interfaces were operational and correctly addressed, connectivity between the MikroTik router and the FortiGate was fully established, and the FortiGate received the relayed requests and generated DHCP OFFER messages addressed to the relay agent (172.16.128.49). The relay agent, however, returned these offers on the FortiGate-facing link instead of delivering them to the client network. The client therefore never received an offer, retransmitted its DISCOVER messages, and ultimately fell back to a link-local (APIPA) address.

Correcting the relay interface to ether2 resolved the issue, as confirmed by the lease, the connected route and the default route (via 172.16.128.49) obtained by Linux_desktop.

**Recommendations**
- Verify that the interface assigned to a DHCP relay is the one facing the DHCP clients, and that the relay's local address belongs to that interface.
- Use descriptive relay names and interface comments in order to reduce the risk of misassignment.
- Include `ip dhcp-relay print` in the standard verification checklist for relayed DHCP deployments, together with packet captures on both the client-facing and server-facing interfaces.