# DHCP Requests Not Reaching the DHCP Server

## SUMMARY

1. VPC1 repeatedly sent DHCP Discover messages but did not receive a DHCP Offer.
2. The DHCP server had no active bindings, and the router relay configuration was reviewed.
3. The DHCP server was unable to ping its default gateway, 192.168.3.254.
4. SW3 interface Ethernet0/3, connected to the DHCP server, was configured in VLAN 30 instead of VLAN 40.
5. The switchport was reassigned to VLAN 40.
6. Connectivity to the DHCP server's gateway was restored, and VPC1 successfully completed the DHCP exchange and received an address.

## 1. PROBLEM DESCRIPTION
DHCP requests from hosts were not reaching the DHCP server. VPC1 repeatedly sent DHCP Discover messages but was unable to locate a DHCP server.
After gateway connectivity was restored, VPC1's DHCP process was retested to verify that the client could complete the DHCP exchange.

#### VPC1
```cisco
VPC1> ip dhcp -d
Opcode: 1 (REQUEST)
Client IP Address: 0.0.0.0
Your IP Address: 0.0.0.0
Server IP Address: 0.0.0.0
Gateway IP Address: 0.0.0.0
Client MAC Address: 00:50:79:66:68:2e
Option 53: Message Type = Discover
Option 12: Host Name = VPC1
Option 61: Client Identifier = Hardware Type=Ethernet MAC Address = 00:50:79:66:68:2
e

Opcode: 1 (REQUEST)
Client IP Address: 0.0.0.0
Your IP Address: 0.0.0.0
Server IP Address: 0.0.0.0
Gateway IP Address: 0.0.0.0
Client MAC Address: 00:50:79:66:68:2e
Option 53: Message Type = Discover
Option 12: Host Name = VPC1
Option 61: Client Identifier = Hardware Type=Ethernet MAC Address = 00:50:79:66:68:2
e

Opcode: 1 (REQUEST)
Client IP Address: 0.0.0.0
Your IP Address: 0.0.0.0
Server IP Address: 0.0.0.0
Gateway IP Address: 0.0.0.0
Client MAC Address: 00:50:79:66:68:2e
Option 53: Message Type = Discover
Option 12: Host Name = VPC1
Option 61: Client Identifier = Hardware Type=Ethernet MAC Address = 00:50:79:66:68:2
e


Can't find dhcp server
```

#### DHCP
```cisco
DHCP#sh ip dhcp binding
Bindings from all pools not associated with VRF:
IP address          Client-ID/     Lease expiration        Type
    Hardware address/
    User name
```

The router configurations had recently been configured and checked, so the initial investigation considered them less likely to be the source of the issue. The interface addresses and DHCP relay configuration were reviewed on both routers.

#### R1
```cisco
R1#sh ip inter brief | begin Vlan
Vlan10                 192.168.0.1     YES NVRAM  up                    up      
Vlan20                 192.168.1.1     YES NVRAM  up                    up      
Vlan30                 192.168.2.2     YES NVRAM  up                    up      
Vlan40                 192.168.3.2     YES NVRAM  up                    up      
R1#
R1#
R1#sh run | sec helper-address
 ip helper-address 192.168.3.10 
 ip helper-address 192.168.3.10 
 ip helper-address 192.168.3.10 
 ip helper-address 192.168.3.10 
```

#### R2
```cisco
R2#sh ip inter brief | begin Vlan
Vlan10                 192.168.0.2     YES NVRAM  up                    up      
Vlan20                 192.168.1.2     YES NVRAM  up                    up      
Vlan30                 192.168.2.1     YES NVRAM  up                    up      
Vlan40                 192.168.3.1     YES NVRAM  up                    up      
R2#
R2#sh run | sec helper-address
 ip helper-address 192.168.3.10 
 ip helper-address 192.168.3.10 
 ip helper-address 192.168.3.10 
 ip helper-address 192.168.3.10 
```

A misconfiguration affecting the DHCP server's connectivity was suspected.
## 2. TROUBLESHOOTING METHODOLOGY
### 2.1. CHECK DHCP SERVER'S REACHABILITY
#### DHCP
```cisco
DHCP#ping 192.168.3.254
Type escape sequence to abort.
Sending 5, 100-byte ICMP Echos to 192.168.3.254, timeout is 2 seconds:
.....
Success rate is 0 percent (0/5)
```
**Finding:** The DHCP server was unable to reach its default gateway, 192.168.3.254.

The switchport configuration on SW3, where the DHCP server was connected, was inspected next.
#### SW3
```cisco
SW3#show interfaces ethernet 0/3 switchport
Name: Et0/3
Switchport: Enabled
Administrative Mode: static access
Operational Mode: static access
Administrative Trunking Encapsulation: negotiate
Operational Trunking Encapsulation: native
Negotiation of Trunking: Off
Access Mode VLAN: 30 (IT)
Trunking Native Mode VLAN: 1 (default)
Administrative Native VLAN tagging: enabled
Voice VLAN: none
Administrative private-vlan host-association: none 
Administrative private-vlan mapping: none 
Administrative private-vlan trunk native VLAN: none
Administrative private-vlan trunk Native VLAN tagging: enabled
Administrative private-vlan trunk encapsulation: dot1q
Administrative private-vlan trunk normal VLANs: none
Administrative private-vlan trunk associations: none
Administrative private-vlan trunk mappings: none
Operational private-vlan: none
Trunking VLANs Enabled: ALL
Pruning VLANs Enabled: 2-1001
Capture Mode Disabled
Capture VLANs Allowed: ALL
          
Protected: false
Appliance trust: none
```
**Finding:** The switchport connected to the DHCP server was configured as an access port in VLAN 30 (IT), rather than VLAN 40, the server's intended VLAN.


## 3. SOLUTION
Reconfigure SW3's switchport connected to the DHCP server to use the correct access VLAN (VLAN 40).
#### SW3
```cisco
SW3(config-if)#swi acc vlan 40
```
## 4. VERIFICATION

First, connectivity between the DHCP server and its default gateway was retested.

#### DHCP
```cisco
DHCP#ping 192.168.3.254
Type escape sequence to abort.
Sending 5, 100-byte ICMP Echos to 192.168.3.254, timeout is 2 seconds:
!!!!!
Success rate is 100 percent (5/5), round-trip min/avg/max = 1/1/4 ms
```

After gateway connectivity was restored, VPC1's DHCP process was retested to verify that the client could complete the DHCP exchange.

#### VPC1
```cisco
VPC1> ip dhcp -d
Opcode: 1 (REQUEST)
Client IP Address: 0.0.0.0
Your IP Address: 0.0.0.0
Server IP Address: 0.0.0.0
Gateway IP Address: 0.0.0.0
Client MAC Address: 00:50:79:66:68:2e
Option 53: Message Type = Discover
Option 12: Host Name = VPC1
Option 61: Client Identifier = Hardware Type=Ethernet MAC Address = 00:50:79:66:68:2
e

Opcode: 2 (REPLY)
Client IP Address: 0.0.0.0
Your IP Address: 192.168.0.4
Server IP Address: 0.0.0.0
Gateway IP Address: 192.168.0.1
Client MAC Address: 00:50:79:66:68:2e
Option 53: Message Type = Offer
Option 54: DHCP Server = 192.168.3.10
Option 51: Lease Time = 86400
Option 58: Renewal Time = 43200
Option 59: Rebinding Time = 75600
Option 1: Subnet Mask = 255.255.255.0
Option 3: Router = 192.168.0.254

Opcode: 1 (REQUEST)
Client IP Address: 192.168.0.4
Your IP Address: 0.0.0.0
Server IP Address: 0.0.0.0
Gateway IP Address: 0.0.0.0
Client MAC Address: 00:50:79:66:68:2e
Option 53: Message Type = Request
Option 54: DHCP Server = 192.168.3.10
Option 50: Requested IP Address = 192.168.0.4
Option 61: Client Identifier = Hardware Type=Ethernet MAC Address = 00:50:79:66:68:2
e
Option 12: Host Name = VPC1

Opcode: 2 (REPLY)
Client IP Address: 192.168.0.4
Your IP Address: 192.168.0.4
Server IP Address: 0.0.0.0
Gateway IP Address: 192.168.0.1
Client MAC Address: 00:50:79:66:68:2e
Option 53: Message Type = Ack
Option 54: DHCP Server = 192.168.3.10
Option 51: Lease Time = 86400
Option 58: Renewal Time = 43200
Option 59: Rebinding Time = 75600
Option 1: Subnet Mask = 255.255.255.0
Option 3: Router = 192.168.0.254

 IP 192.168.0.4/24 GW 192.168.0.254
```

## 5. ROOT CAUSE AND TECHNICAL ASSESSMENT

The DHCP server was connected to a switchport assigned to VLAN 30 (IT), while the server's IP configuration and default gateway were associated with VLAN 40 (192.168.3.0/24). This VLAN mismatch prevented the server from reaching its default gateway and interfered with DHCP service for clients whose requests were relayed to the server.

After SW3 Ethernet0/3 was assigned to VLAN 40, the DHCP server successfully pinged its default gateway. VPC1 then completed the DHCP DORA exchange (Discover, Offer, Request, Acknowledge) and received 192.168.0.4/24 with gateway 192.168.0.254. The evidence supports the switchport VLAN mismatch as the root cause.
