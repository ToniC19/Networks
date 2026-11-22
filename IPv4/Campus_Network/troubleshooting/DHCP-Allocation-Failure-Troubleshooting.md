# Troubleshooting Case Study: DHCP Allocation Failure Across Multiple VLANs

**Environment:** PNETLab  
**Platform:** Cisco IOS virtual devices and VPCS  
**Category:** Network Services / DHCP / Routing  
**Status:** Resolved

---

## 1. Problem Description

End hosts across multiple VLANs were unable to obtain IPv4 configurations dynamically from the centralized DHCP server.

When attempting to acquire an IP address, clients returned the following message:

```text
VPC2> ip dhcp -d

Opcode: 1 (REQUEST)
Client IP Address: 0.0.0.0
Your IP Address: 0.0.0.0
Server IP Address: 0.0.0.0
Gateway IP Address: 0.0.0.0
Client MAC Address: 00:50:79:66:68:19
Option 53: Message Type = Discover
Option 12: Host Name = VPC2

Can't find dhcp server
```

**Lab-specific consideration:** Due to difficulties emulating dedicated servers in the laboratory environment, a Cisco IOS router was configured to operate as the DHCP server.

### Network addressing scheme

The DHCP server was configured with three address pools:

| Department | Network | Default Gateway |
|---|---|---|
| SALES | 192.168.0.0/24 | 192.168.0.254 |
| ADM | 192.168.1.0/24 | 192.168.1.254 |
| IT | 192.168.2.0/24 | 192.168.2.254 |

DHCP server address: `192.168.3.10`

---

## 2. Troubleshooting Methodology

### 2.1. Determine the Scope of the Problem

**Objective:** Establish whether DHCP failure was isolated to a particular VLAN or affected the entire network.

DHCP discovery attempts were performed on different departmental VLANs.

**ADM – VPC3**

```text
VPC3> ip dhcp -d

Opcode: 1 (REQUEST)
Client IP Address: 0.0.0.0
Your IP Address: 0.0.0.0
Server IP Address: 0.0.0.0
Gateway IP Address: 0.0.0.0
Client MAC Address: 00:50:79:66:68:13
Option 53: Message Type = Discover
Option 12: Host Name = VPC3

Can't find dhcp server
```

**IT – VPC5**

```text
Opcode: 1 (REQUEST)
Client IP Address: 0.0.0.0
Your IP Address: 0.0.0.0
Server IP Address: 0.0.0.0
Gateway IP Address: 0.0.0.0
Client MAC Address: 00:50:79:66:68:12
Option 53: Message Type = Discover
Option 12: Host Name = VPC5

Can't find dhcp server
```

**Finding:**

The failure was not isolated to a single department. Clients in SALES, ADM, and IT were all unable to obtain DHCP configurations.

This suggested a problem involving a shared network component, such as the DHCP server, DHCP relay infrastructure, or server connectivity.

### 2.2. Verify DHCP Relay Configuration

**Objective:** Determine whether the default gateways were properly configured to forward DHCP requests to the centralized server.

The `ip helper-address` configuration was inspected on the routers responsible for inter-VLAN routing.

**R1 – SALES and ADM**

```cisco
R1# show running-config | section helper

 ip helper-address 192.168.3.10
 ip helper-address 192.168.3.10
 ip helper-address 192.168.3.10
```

**R2 – IT**

```cisco
R2# show running-config | section helper

 ip helper-address 192.168.3.10
 ip helper-address 192.168.3.10
 ip helper-address 192.168.3.10
```

**Finding:**

DHCP relay addresses pointing to `192.168.3.10` were present on the inspected gateways.

No obvious missing DHCP relay configuration was identified.

The investigation therefore proceeded toward verifying connectivity to the DHCP server.

### 2.3. Test DHCP Server Reachability

**Objective:** Verify whether the default gateways could communicate with the DHCP server using its statically configured IP address.

ICMP connectivity tests were performed from both gateway routers.

**R1**

```cisco
R1# ping 192.168.3.10

Type escape sequence to abort.
Sending 5, 100-byte ICMP Echos to 192.168.3.10,
timeout is 2 seconds:
.....
Success rate is 0 percent (0/5)
```

**R2**

```cisco
R2# ping 192.168.3.10

Type escape sequence to abort.
Sending 5, 100-byte ICMP Echos to 192.168.3.10,
timeout is 2 seconds:
.....
Success rate is 0 percent (0/5)
```

**Finding:**

Neither gateway could successfully reach the DHCP server.

This shifted the investigation toward the server's interface status and routing configuration.

### 2.4. Inspect DHCP Server Interface Status

**Objective:** Determine whether the DHCP server had an operational interface connecting it to the network.

The server's interface status was inspected using:

```cisco
DHCP# show ip interface brief
```

Relevant output:

```text
Interface     IP-Address     OK? Method Status                  Protocol

Ethernet0/0   192.168.3.10   YES NVRAM  administratively down   down
Ethernet0/1   unassigned     YES NVRAM  administratively down   down
Ethernet0/2   unassigned     YES NVRAM  administratively down   down
Ethernet0/3   unassigned     YES NVRAM  administratively down   down
```

The DHCP pools were also inspected:

```cisco
DHCP# show running-config | section dhcp

ip dhcp excluded-address 192.168.0.254
ip dhcp excluded-address 192.168.1.254
ip dhcp excluded-address 192.168.2.254

ip dhcp pool SALES
 network 192.168.0.0 255.255.255.0
 default-router 192.168.0.254

ip dhcp pool ADM
 network 192.168.1.0 255.255.255.0
 default-router 192.168.1.254

ip dhcp pool IT
 network 192.168.2.0 255.255.255.0
 default-router 192.168.2.254
```

**Finding:**

The DHCP pools were configured, but the server's Ethernet0/0 interface was administratively down.

This was the first identified fault.

---

## 3. Corrective Actions

### 3.1. Enable the DHCP Server Interface

The first corrective action was to enable Ethernet0/0.

```cisco
DHCP(config)# interface ethernet 0/0
DHCP(config-if)# no shutdown
```

The router reported the interface state transition:

```text
%LINK-3-UPDOWN: Interface Ethernet0/0, changed state to up
```

However, another DHCP discovery attempt still failed.

**Important observation:** Enabling the interface restored its operational state, but it did not resolve the entire connectivity problem.

Further investigation was necessary.

### 3.2. Inspect the DHCP Server Routing Table

**Objective:** Verify whether the DHCP server had a route toward the client networks and their respective relay agents.

Because the DHCP server was implemented using a router, its routing table was inspected.

```cisco
DHCP# show ip route
```

Relevant output:

```text
Gateway of last resort is not set

192.168.3.0/24 is variably subnetted,
2 subnets, 2 masks

C    192.168.3.0/24 is directly connected, Ethernet0/0
L    192.168.3.10/32 is directly connected, Ethernet0/0
```

**Finding:**

The routing table contained only the directly connected server subnet.

There was no route to the departmental networks:

- 192.168.0.0/24
- 192.168.1.0/24
- 192.168.2.0/24

The DHCP server therefore lacked a route toward the networks from which the DHCP requests originated.

### 3.3. Configure a Default Route

The server's default gateway was `192.168.3.254`.

A static default route was configured:

```cisco
DHCP(config)# ip route 0.0.0.0 0.0.0.0 192.168.3.254
```

The routing table was inspected again:

```cisco
DHCP# show ip route
```

Relevant output:

```text
Gateway of last resort is 192.168.3.254
to network 0.0.0.0

S* 0.0.0.0/0 [1/0] via 192.168.3.254

192.168.3.0/24 is variably subnetted,
2 subnets, 2 masks

C    192.168.3.0/24 is directly connected, Ethernet0/0
L    192.168.3.10/32 is directly connected, Ethernet0/0
```

The default route was now present, providing a next hop for destinations not covered by more specific routing entries.

---

## 4. Verification and Results

Following the interface and routing corrections, another DHCP discovery attempt was performed.

**VPC2 — verify hostname in original capture before publication**

```text
Opcode: 1 (REQUEST)
Client IP Address: 0.0.0.0
Your IP Address: 0.0.0.0
Server IP Address: 0.0.0.0
Gateway IP Address: 0.0.0.0
Client MAC Address: 00:50:79:66:68:1a
Option 53: Message Type = Discover
Option 12: Host Name = VPC1

Opcode: 2 (REPLY)
Client IP Address: 192.168.0.2
Your IP Address: 192.168.0.2
Server IP Address: 0.0.0.0
Gateway IP Address: 192.168.0.1
Client MAC Address: 00:50:79:66:68:1a
Option 53: Message Type = Ack
Option 54: DHCP Server = 192.168.3.10
Option 51: Lease Time = 86400
Option 58: Renewal Time = 43200
Option 59: Rebinding Time = 75600
Option 1: Subnet Mask = 255.255.255.0
Option 3: Router = 192.168.0.254

IP 192.168.0.2/24 GW 192.168.0.254
```

**Result:**

The client successfully obtained an IPv4 configuration from the centralized DHCP server.

The received configuration contained:

| Parameter | Assigned value |
|---|---|
| IP address | 192.168.0.2 |
| Subnet mask | 255.255.255.0 |
| Default gateway | 192.168.0.254 |
| DHCP server | 192.168.3.10 |
| Lease duration | 86400 seconds |

The successful DHCP acknowledgment confirmed that the server could process the request and provide an address to the client.

---

## 5. Root Cause Analysis

The investigation identified two independent configuration problems on the DHCP server.

### Fault 1 – Administratively Down Interface

The server's Ethernet0/0 interface, configured with IP address `192.168.3.10`, was administratively down.

Consequently, the server could not communicate with the network.

**Resolution:** Enable Ethernet0/0 using `no shutdown`.

### Fault 2 – Missing Return Route

After the interface was enabled, DHCP allocation was still unsuccessful.

The DHCP server's routing table contained only its directly connected subnet, with no default route toward the client networks.

Although DHCP relay agents were configured on the gateways, the server also needed a valid path to reach the relay agents when responding to DHCP requests.

**Resolution:** Configure a default route through `192.168.3.254`.

### Why the Second Fault Matters

DHCP relay agents allow clients to obtain addresses from servers located outside their local broadcast domains.

The relay agent forwards the client's DHCP broadcast request to the remote server, providing information that identifies the originating subnet.

The server then uses this information to select the appropriate DHCP pool and construct its response.

A valid return path is also necessary for the server's response to reach the relay agent.

Therefore, correctly configured DHCP relay agents alone are insufficient if the DHCP server lacks the necessary routing information.

---

## 6. Summary

1. Clients across SALES, ADM, and IT were unable to obtain DHCP configurations. Initial investigation focused on possible DHCP relay misconfiguration.
2. Inspection of `show running-config | section helper` confirmed that DHCP relay addresses were configured on the inspected default gateways.
3. Connectivity tests to the DHCP server (`192.168.3.10`) failed from both gateway routers.
4. Inspection of `show ip interface brief` on the DHCP server revealed that its Ethernet0/0 interface was administratively down.
5. Enabling the interface did not resolve the problem. Further investigation revealed that the DHCP server had no route to the client networks.
6. A default route was configured through `192.168.3.254` using `ip route 0.0.0.0 0.0.0.0 192.168.3.254`.
7. Following both corrections, the tested client successfully obtained its DHCP configuration.

---

## 7. Final Outcome

**Status: Resolved**

The DHCP allocation failure was resolved after identifying and correcting two independent issues:

- The DHCP server's Ethernet0/0 interface was administratively down.
- The DHCP server lacked a default route toward the client networks.

Following these corrections, the DHCP server successfully assigned an IPv4 address and network configuration to the tested client.

**Technologies and concepts demonstrated:**

- DHCP server configuration
- DHCP relay (`ip helper-address`)
- DHCP DORA process
- IPv4 routing
- Static default routes
- Interface administration and troubleshooting
- Systematic network troubleshooting

**Laboratory:** PNETLab — Cisco IOS virtual devices and VPCS.
