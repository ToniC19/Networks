# BGP Connectivity Failure to AS 30 — Troubleshooting Report

## SUMMARY

1. VPC11 in AS 40 could not reach the `192.168.2.0/24`, `192.168.3.0/24`, and `192.168.4.0/24` networks in AS 30. Its ping to `192.168.2.1` returned ICMP Destination Host Unreachable from `172.17.0.254`.
2. ASBR1 had no route to `192.168.2.0/24`. Its BGP summary showed an established BGP session with ASBR3 (AS 30).
3. ASBR3 also had no route to `192.168.2.0/24`. Its OSPF neighbor output showed an adjacency with R2 (router ID `7.7.7.7`), but the OSPF routing table did not contain R2's loopback (`7.7.7.7/32`). Its BGP summary likewise showed no session with R2.
4. R2's BGP configuration already included neighbor statements for ASBR3 and R4, but its Loopback7 was not enabled for OSPF. This prevented the loopback address used for iBGP peering from being advertised through the underlying IGP. ASBR3 also lacked the neighbor configuration for R2.
5. R2's BGP configuration was updated to advertise the three LAN prefixes, Loopback7 was enabled in OSPF Area 1, and ASBR3 was configured to peer with R2 using Loopback7 as the update source.
6. Post-change outputs showed R2 and ASBR3 with established iBGP neighbors and BGP routes on R2. VPC11 then successfully pinged the three target addresses (`192.168.2.1`, `192.168.3.1`, and `192.168.4.1`).

## 1. PROBLEM DESCRIPTION

VPC11 was unable to reach the `192.168.2.0/24` network in AS 30.

### VPC11

```text
VPC11> ping 192.168.2.1

*172.17.0.254 icmp_seq=1 ttl=255 time=1.397 ms (ICMP type:3, code:1, Destination host unreachable)
*172.17.0.254 icmp_seq=2 ttl=255 time=0.594 ms (ICMP type:3, code:1, Destination host unreachable)
*172.17.0.254 icmp_seq=3 ttl=255 time=0.833 ms (ICMP type:3, code:1, Destination host unreachable)
*172.17.0.254 icmp_seq=4 ttl=255 time=0.864 ms (ICMP type:3, code:1, Destination host unreachable)
*172.17.0.254 icmp_seq=5 ttl=255 time=0.756 ms (ICMP type:3, code:1, Destination host unreachable)
```

The ICMP error was returned by `172.17.0.254`, identified as VPC11's gateway in the report. The gateway's error indicated that it could not forward the packet toward the requested destination at that point. The investigation therefore began by checking the routing information available on ASBR1.

## 2. TROUBLESHOOTING METHODOLOGY

### 2.1. Check ASBR1's route to the destination

#### ASBR1

```cisco
ASBR1#show ip route 192.168.2.0
% Network not in table
```

ASBR1 had no route to `192.168.2.0/24` in its routing table. Its BGP neighbor status was checked next to determine whether BGP was functioning and whether routes could be learned from the neighboring autonomous systems.

### 2.2. Check ASBR1's BGP neighbors

#### ASBR1

```cisco
ASBR1#show ip bgp summary
BGP router identifier 1.1.1.1, local AS number 40

Neighbor        V           AS MsgRcvd MsgSent   TblVer  InQ OutQ Up/Down  State/PfxRcd
2.2.2.2         4           50       0       0        1    0    0 never    Active
3.3.3.3         4           30     103     103        9    0    0 01:29:45        2
```

ASBR1's BGP session with ASBR3 (`3.3.3.3`, AS 30) was established and had received two prefixes. Its session with ASBR2 (`2.2.2.2`, AS 50) was in the Active state.

The established session with ASBR3 did not, by itself, guarantee that ASBR1 had a route to every network in AS 30. The destination prefix still needed to be present in the BGP process and propagated appropriately.

### 2.3. Check ASBR3's routing table

#### ASBR3

```cisco
ASBR3#show ip route 192.168.2.0
% Network not in table
```

ASBR3 also had no route to `192.168.2.0/24`. The underlying OSPF and BGP status were inspected to identify whether the internal AS 30 routing and peering configuration were complete.

### 2.4. Check ASBR3's OSPF and BGP information

#### ASBR3 — OSPF neighbors

```cisco
ASBR3#show ip ospf neighbor

Neighbor ID     Pri   State           Dead Time   Address         Interface
4.4.4.4           1   FULL/DR         00:00:34    10.0.0.34       Ethernet0/1
7.7.7.7           1   FULL/DROTHER    00:00:33    10.0.0.36       Ethernet0/1
1.1.1.1           1   FULL/BDR        00:00:33    10.0.0.21       Ethernet0/0
```

ASBR3 had an OSPF adjacency with R2 (router ID `7.7.7.7`), as well as with R4 and ASBR1.

#### ASBR3 — OSPF routes

```cisco
ASBR3#show ip route ospf

Gateway of last resort is not set

1.0.0.0/32 is subnetted, 1 subnets
O        1.1.1.1 [110/11] via 10.0.0.21, Ethernet0/0

2.0.0.0/32 is subnetted, 1 subnets
O        2.2.2.2 [110/31] via 10.0.0.34, Ethernet0/1

4.0.0.0/32 is subnetted, 1 subnets
O        4.4.4.4 [110/11] via 10.0.0.34, Ethernet0/1

5.0.0.0/32 is subnetted, 1 subnets
O        5.5.5.5 [110/21] via 10.0.0.34, Ethernet0/1

6.0.0.0/32 is subnetted, 1 subnets
O        6.6.6.6 [110/31] via 10.0.0.34, Ethernet0/1

10.0.0.0/8 is variably subnetted, 9 subnets, 3 masks
O        10.0.0.0/30  [110/40] via 10.0.0.34, Ethernet0/1
O        10.0.0.4/30  [110/40] via 10.0.0.34, Ethernet0/1
O        10.0.0.12/30 [110/20] via 10.0.0.34, Ethernet0/1
O        10.0.0.16/30 [110/30] via 10.0.0.34, Ethernet0/1
```

The OSPF neighbor output showed that the adjacency with R2 was Full. However, ASBR3's OSPF route output did not show R2's loopback route (`7.7.7.7/32`).

An OSPF adjacency over a shared link can be established even if a neighbor's loopback is not being advertised. The adjacency proves the routers exchanged OSPF information on that link; it does not prove that every interface or loopback on the neighbor is being advertised.

#### ASBR3 — BGP neighbors

```cisco
ASBR3#show ip bgp summary
BGP router identifier 3.3.3.3, local AS number 30

Neighbor        V           AS MsgRcvd MsgSent   TblVer  InQ OutQ Up/Down  State/PfxRcd
1.1.1.1         4           40     120     120        9    0    0 01:45:09        2
4.4.4.4         4           30     102     102        9    0    0 01:28:22        2
```

ASBR3 had established BGP sessions with ASBR1 (AS 40) and R4 (AS 30), but no BGP session with R2 was shown.

This was a separate issue from the OSPF adjacency: OSPF connectivity on the shared link was working, but the iBGP session between ASBR3 and R2 was not established.

### 2.5. Check R2's BGP configuration

#### R2

```cisco
R2#show running-config | section bgp
router bgp 30
 bgp log-neighbor-changes
 neighbor 3.3.3.3 remote-as 30
 neighbor 3.3.3.3 update-source Loopback7
 neighbor 4.4.4.4 remote-as 30
 neighbor 4.4.4.4 update-source Loopback7
```

R2 was configured with BGP neighbor statements for ASBR3 (`3.3.3.3`) and R4 (`4.4.4.4`), both in AS 30. Loopback7 was configured as the update source.

The neighbor statements existed on R2, but the corresponding configuration was missing on ASBR3. Additionally, the loopback used as the source address for the iBGP session was not being advertised through OSPF.

### 2.6. Check whether R2's loopback is advertised in OSPF

#### R2

```cisco
R2#show ip ospf interface loopback 7
%OSPF: OSPF not enabled on Loopback7
```

The output confirmed that OSPF was not enabled on Loopback7.

Because R2 was using Loopback7 as the source of its iBGP session, the loopback's address needed to be reachable through the underlying routing protocol. Without that reachability, the other router could not reliably route its BGP TCP connection toward R2's loopback address.

The investigation identified two configuration gaps relevant to establishing the iBGP session:

- Loopback7 was not advertised through OSPF.
- ASBR3 lacked the BGP neighbor configuration for R2.

The target LAN prefixes also needed to be originated into BGP from R2 so they could be propagated through AS 30 and toward AS 40.

## 3. SOLUTION

Three configuration changes were made: enabling OSPF on R2's Loopback7, originating the three LAN prefixes in R2's BGP process, and configuring ASBR3's iBGP neighbor relationship with R2.

### 3.1. Enable OSPF on R2's Loopback7

#### R2

```cisco
R2(config)#interface loopback 7
R2(config-if)#ip ospf 1 area 1
```

This enabled OSPF on Loopback7 in Area 1, allowing the loopback prefix to be advertised into the IGP and made reachable to other routers in the OSPF domain.

### 3.2. Advertise the target LAN prefixes through BGP

#### R2

```cisco
R2(config)#router bgp 30
R2(config-router)#network 192.168.2.0 mask 255.255.255.0
R2(config-router)#network 192.168.3.0 mask 255.255.255.0
R2(config-router)#network 192.168.4.0 mask 255.255.255.0
```

The BGP `network` statements originated the specified prefixes into BGP, provided that each exact prefix/mask was present in R2's routing table.

These routes could then be advertised to R2's established BGP neighbors, subject to BGP policy and the usual iBGP/eBGP propagation rules.

### 3.3. Configure the iBGP neighbor on ASBR3

#### ASBR3

```cisco
ASBR3(config)#router bgp 30
ASBR3(config-router)#neighbor 7.7.7.7 remote-as 30
ASBR3(config-router)#neighbor 7.7.7.7 update-source loopback 3
```

This configured ASBR3 to establish an iBGP session with R2 (`7.7.7.7`) using Loopback3 as the local source.

## 4. VERIFICATION

### 4.1. Verify R2's BGP sessions

#### R2

```cisco
R2#show ip bgp summary
BGP router identifier 7.7.7.7, local AS number 30

Neighbor        V           AS MsgRcvd MsgSent   TblVer  InQ OutQ Up/Down  State/PfxRcd
3.3.3.3         4           30      23      21        8    0    0 00:14:58        2
4.4.4.4         4           30      20      20        8    0    0 00:12:17        2
```

R2's BGP summary showed both neighbors established, with received-prefix counts of 2.

### 4.2. Verify BGP routes on R2

#### R2

```cisco
R2#show ip route bgp

Gateway of last resort is not set

172.17.0.0/24 is subnetted, 1 subnets
B        172.17.0.0 [200/0] via 1.1.1.1

172.18.0.0/24 is subnetted, 1 subnets
B        172.18.0.0 [200/0] via 1.1.1.1

B     192.168.0.0/24 [200/0] via 5.5.5.5
B     192.168.1.0/24 [200/0] via 5.5.5.5
```

R2 had BGP routes installed in its routing table, including `172.17.0.0/24`, `172.18.0.0/24`, `192.168.0.0/24`, and `192.168.1.0/24`.

This output demonstrates that R2 was learning and installing BGP routes. It does not, on its own, prove that the three `192.168.2.0/24` through `192.168.4.0/24` prefixes were installed on every router in the path toward AS 40; end-to-end ping tests provide additional evidence for connectivity.

### 4.3. Verify the iBGP session on ASBR3

#### ASBR3

```cisco
ASBR3#show ip bgp summary
BGP router identifier 3.3.3.3, local AS number 30

Neighbor        V           AS MsgRcvd MsgSent   TblVer  InQ OutQ Up/Down  State/PfxRcd
1.1.1.1         4           40      58      58       28    0    0 00:48:15        2
4.4.4.4         4           30      57      57       28    0    0 00:48:09        2
7.7.7.7         4           30      29      31       28    0    0 00:22:01        3
```

ASBR3's BGP summary now showed the iBGP neighbor R2 (`7.7.7.7`) established, with three prefixes received.

### 4.4. Verify end-to-end connectivity from VPC11

#### VPC11

```text
VPC11> ping 192.168.2.1

84 bytes from 192.168.2.1 icmp_seq=1 ttl=253 time=1.945 ms
84 bytes from 192.168.2.1 icmp_seq=2 ttl=253 time=1.615 ms
84 bytes from 192.168.2.1 icmp_seq=3 ttl=253 time=1.531 ms
```

```text
VPC11> ping 192.168.3.1

84 bytes from 192.168.3.1 icmp_seq=1 ttl=253 time=2.231 ms
84 bytes from 192.168.3.1 icmp_seq=2 ttl=253 time=2.183 ms
84 bytes from 192.168.3.1 icmp_seq=3 ttl=253 time=1.556 ms
```

```text
VPC11> ping 192.168.4.1

84 bytes from 192.168.4.1 icmp_seq=1 ttl=253 time=1.580 ms
84 bytes from 192.168.4.1 icmp_seq=2 ttl=253 time=1.651 ms
84 bytes from 192.168.4.1 icmp_seq=3 ttl=253 time=1.615 ms
```

VPC11 successfully pinged all three target addresses, demonstrating end-to-end IP connectivity to the tested destinations.

## 5. ROOT CAUSE AND TECHNICAL ASSESSMENT

The lab exposed a combination of routing-advertisement and BGP-neighbor configuration issues within AS 30.

R2's Loopback7 was being used as the source of its iBGP sessions but was not enabled in OSPF. As a result, the loopback's address was not being advertised through the IGP, which undermined the reachability required for loopback-based iBGP peering.

ASBR3 also lacked a BGP neighbor statement for R2. Although R2's configuration already included a neighbor statement for ASBR3, BGP neighbor configuration is not automatically reciprocal: both routers must configure the relationship.

Finally, R2 needed to originate the target LAN prefixes (`192.168.2.0/24`, `192.168.3.0/24`, and `192.168.4.0/24`) into BGP. The `network` statements were added to R2's BGP process.

After these changes, the BGP summaries showed the iBGP relationship established, and VPC11 successfully pinged the three destination addresses.

### Evidence and interpretation notes

- The OSPF Full adjacency between ASBR3 and R2 was evidence of OSPF neighbor connectivity on the shared link, not evidence that R2's loopback was advertised.
- The original BGP summary on ASBR3 did not show a neighbor entry for R2. The neighbor configuration was added on ASBR3.
- `show ip route bgp` on R2 showed several learned BGP routes, but not the three target LAN routes in the excerpt. The end-to-end ping results are the direct evidence that the three tested destination IPs became reachable from VPC11.
- The initial failure was reported by VPC11's gateway (`172.17.0.254`) as Destination Host Unreachable. The subsequent successful tests show that forwarding to the three tested destination addresses was restored.

## TECHNOLOGIES AND COMMANDS

- BGP (eBGP and iBGP)
- OSPF
- Loopback interfaces and update-source
- BGP route origination using `network` statements
- `show ip route`
- `show ip bgp summary`
- `show ip route ospf`
- `show ip route bgp`
- `show ip ospf neighbor`
- `show ip ospf interface`
- `show running-config | section bgp`
- ICMP ping
