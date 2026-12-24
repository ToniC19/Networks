# DHCP Service Failure: FortiGate Not Responding to Relayed DHCP Requests (Missing Return Route to Relay Subnet)

## SUMMARY

1. The host Linux_desktop was unable to obtain an IPv4 address via DHCP on the 172.16.128.48/28 network.
2. The interface configuration and Layer 3 connectivity of the point-to-point link (172.16.128.64/30) between the MikroTik router and the FortiGate were verified and found to be correct.
3. The DHCP relay configuration on the MikroTik router (interface ether2, DHCP server 172.16.128.65, local address 172.16.128.49) was verified and found to be correct.
4. Packet captures on both devices confirmed that relayed DHCP requests reached the FortiGate, but no reply was returned to the MikroTik router.
5. The FortiGate DHCP debug output reported "Network is unreachable", and its routing table contained no route to the 172.16.128.48/28 network in which the relay agent (172.16.128.49) resides.
6. A static route to 172.16.128.48/28 via 172.16.128.66 on port2 was added to the FortiGate; Linux_desktop subsequently obtained the address 172.16.128.52/28 via DHCP.

## 1. PROBLEM DESCRIPTION
Linux_desktop was unable to complete the DHCP configuration process on the 172.16.128.48/28 network.

## 2. TROUBLESHOOTING METHODOLOGY
### 2.1. VERIFICATION OF INTERFACE CONFIGURATIONS ON THE MIKROTIK ROUTER AND THE FORTIGATE

#### MIKROTIK
```RouterOS
[admin@CHR] > ip address print
Columns: ADDRESS, NETWORK, INTERFACE, VRF
# ADDRESS           NETWORK        INTERFACE  VRF
0 172.16.128.66/30  172.16.128.64  ether1     main
1 172.16.128.49/28  172.16.128.48  ether2     main
```
Interface ether1 faces the FortiGate. Both devices are configured within the 172.16.128.64/30 network, where the FortiGate uses 172.16.128.65 and the MikroTik router uses 172.16.128.66.

#### FORTIGATE
```FortiOS
FGT-VM64-KVM-4TSHTX # get system interface physical
    == [onboard]
        ==[port2]
                mode: static
                ip: 172.16.128.65 255.255.255.252
                ipv6: ::/0
                status: up
                speed: 10000Mbps (Duplex: full)
                FEC: none
                FEC_cap: none

```
It is also necessary to confirm that the interfaces are in an operational (up) state.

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

[admin@CHR] > ping 172.16.128.65
  SEQ HOST                                     SIZE TTL TIME       STATUS
    0 172.16.128.65                              56 255 2ms270us
    1 172.16.128.65                              56 255 2ms164us
    2 172.16.128.65                              56 255 2ms84us
    3 172.16.128.65                              56 255 1ms945us
    4 172.16.128.65                              56 255 1ms830us
    5 172.16.128.65                              56 255 1ms15us
    sent=6 received=6 packet-loss=0% min-rtt=1ms15us avg-rtt=1ms884us
   max-rtt=2ms270us


```
The interfaces are operational, and the connectivity test completed successfully.

### 2.2. VERIFICATION OF THE DHCP RELAY CONFIGURATION ON THE MIKROTIK ROUTER
#### MIKROTIK
```RouterOS
[admin@CHR] > ip dhcp-relay print
Columns: NAME, INTERFACE, DHCP-SERVER, LOCAL-ADDRESS
# NAME         INTERFACE  DHCP-SERVER    LOCAL-ADDRESS
0 DHCP_VLAN_1  ether2     172.16.128.65  172.16.128.49

```
The relay configuration was found to be correct.
To obtain more precise information, a packet-level inspection was performed.

### 2.3. PACKET CAPTURE ANALYSIS
#### Wireshark capture on interface ether1 of the MikroTik router
![Wireshark capture on ether1 showing DHCP Discover and Request packets from 172.16.128.66 to 172.16.128.65](image.png)


The same inspection can also be performed using the built-in tool on the MikroTik router:
```RouterOS
[admin@CHR] > tool sniffer quick interface=ether1 ip-protocol=udp port=67,68
Columns: INTERFACE, TIME, NUM, DIR, SRC-MAC, DST-MAC
INTERFACE  TIME    NUM  DIR  SRC-MAC            DST-MAC
ether1     2.09      1  ->   50:30:15:00:5F:00  50:44:E8:00:5C:01
ether1     6.347     2  ->   50:30:15:00:5F:00  50:44:E8:00:5C:01
ether1     14.905    3  ->   50:30:15:00:5F:00  50:44:E8:00:5C:01
ether1     31.15     4  ->   50:30:15:00:5F:00  50:44:E8:00:5C:01

```
Packets were being forwarded toward the FortiGate; however, no response packets were observed in the opposite direction.
The configuration of the FortiGate was therefore examined further.

### 2.4. PACKET CAPTURE AND LOG ANALYSIS ON THE FORTIGATE
```FortiOS
FGT-VM64-KVM-4TSHTX # diagnose sniffer packet port2 'port 67 or port 68' 4
Using Original Sniffing Mode
interfaces=[port2/LAN1]
filters=[port 67 or port 68]
10.918890 port2 -- 172.16.128.66.67 -> 172.16.128.65.67: udp 324
14.008484 port2 -- 172.16.128.66.67 -> 172.16.128.65.67: udp 324
22.485028 port2 -- 172.16.128.66.67 -> 172.16.128.65.67: udp 324
3 packets received by filter
0 packets dropped by kernel

```
Only inbound traffic was observed. DHCP server debugging was subsequently enabled:

```FortiOS
FGT-VM64-KVM-4TSHTX # diagnose debug application dhcps -1
Debug messages will be on for 30 minutes.

FGT-VM64-KVM-4TSHTX # [debug]locate_network prhtype(1) pihtype(1)
[debug]find_lease(): leaving function with lease set
[debug]find_lease(): the lease's IP is 172.16.128.52
[note]DHCPDISCOVER from 50:c0:32:00:5d:00 via 172.16.128.49(ethernet)

[debug]sending on port2(ethernet)
[warn]send_packet: Network is unreachable
[warn]send_packet: please consult README file regarding broadcast address.
```
The final log entries indicate that the FortiGate received the requests but was unable to transmit its reply to the destination network.

### 2.5. INSPECTION OF THE FORTIGATE ROUTING TABLE
```FortiOS
FGT-VM64-KVM-4TSHTX # get router info routing-table all
Codes: K - kernel, C - connected, S - static, R - RIP, B - BGP
       O - OSPF, IA - OSPF inter area
       N1 - OSPF NSSA external type 1, N2 - OSPF NSSA external type 2
       E1 - OSPF external type 1, E2 - OSPF external type 2
       i - IS-IS, L1 - IS-IS level-1, L2 - IS-IS level-2, ia - IS-IS inter area
       V - BGP VPNv4, E - BGP EVPN, L - Leaked, D - Directly leaked
       * - candidate default

Routing table for VRF=default(0)
S*      0.0.0.0/0 [5/0] via 192.168.15.1, port1, 00:15:24, [1/0]
C       172.16.128.64/30 is directly connected, port2, 02:15:27
C       192.168.15.0/24 is directly connected, port1, 00:15:24
```
**Issue identified**: The routing table contains no route to the 172.16.128.48/28 network, in which the relay agent (172.16.128.49) resides.

## 3. SOLUTION
A static route toward the relay network was configured on the FortiGate.

#### Fortigate
```FortiOS
FGT-VM64-KVM-4TSHTX # config router static

FGT-VM64-KVM-4TSHTX (static) # edit 1
new entry '1' added

FGT-VM64-KVM-4TSHTX (1) # set dst 172.16.128.49/28

FGT-VM64-KVM-4TSHTX (1) # set gateway 172.16.128.66

FGT-VM64-KVM-4TSHTX (1) # set device port2

FGT-VM64-KVM-4TSHTX (1) # set status enable

```


## 4. VERIFICATION

#### Fortigate
```FortiOS
FGT-VM64-KVM-4TSHTX # get router info routing-table all
Codes: K - kernel, C - connected, S - static, R - RIP, B - BGP
       O - OSPF, IA - OSPF inter area
       N1 - OSPF NSSA external type 1, N2 - OSPF NSSA external type 2
       E1 - OSPF external type 1, E2 - OSPF external type 2
       i - IS-IS, L1 - IS-IS level-1, L2 - IS-IS level-2, ia - IS-IS inter area
       V - BGP VPNv4, E - BGP EVPN, L - Leaked, D - Directly leaked
       * - candidate default

Routing table for VRF=default(0)
S*      0.0.0.0/0 [5/0] via 192.168.15.1, port1, 00:26:45, [1/0]
S       172.16.128.48/28 [10/0] via 172.16.128.66, port2, 00:00:11, [1/0]
C       172.16.128.64/30 is directly connected, port2, 02:26:48
C       192.168.15.0/24 is directly connected, port1, 00:26:45

```
The static route was successfully installed in the routing table.

#### Linux_desktop
![Output of the ip a command on Linux_desktop showing interface ens3 with the dynamically assigned address 172.16.128.52/28](image-1.png)

The DHCP configuration was successfully applied on Linux_desktop, which obtained the address 172.16.128.52/28 dynamically.

## 5. ROOT CAUSE AND TECHNICAL ASSESSMENT

The failure was caused by the absence of a return route on the FortiGate toward the network of the DHCP relay agent.

The DHCP requests from Linux_desktop were broadcast on the 172.16.128.48/28 network and forwarded by the MikroTik relay agent (172.16.128.49) as unicast packets to the FortiGate DHCP server (172.16.128.65). The FortiGate received these requests, selected a lease (172.16.128.52), and attempted to transmit the reply to the relay agent address. However, its routing table contained only the directly connected 172.16.128.64/30 network and a default route via port1, so no valid path existed toward 172.16.128.48/28. As a result, the reply could not be transmitted, and the `Network is unreachable` error was logged.

This was an asymmetric reachability problem: the forward path (relay to server) was functional because both devices share the 172.16.128.64/30 network, whereas the return path (server to relay network) was not defined. The fault therefore resided in the Layer 3 configuration of the FortiGate rather than in the DHCP relay, the interfaces, or the DHCP server scope.

Adding a static route to 172.16.128.48/28 via 172.16.128.66 (the MikroTik interface ether1) on port2 resolved the issue, as confirmed by the routing table and by the successful lease obtained on Linux_desktop.

**Recommendations**
- Ensure that a DHCP server located behind a relay agent always has a route toward the relay's subnet, either through static routing or a dynamic routing protocol.
- Disable debugging after troubleshooting (`diagnose debug disable` and `diagnose debug reset`).
- Document the static route and its purpose in the network documentation to prevent accidental removal.
