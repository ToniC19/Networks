# BGP Loopback Peering Failure — Troubleshooting Report

## SUMMARY

1. ASBR2 and R1 were unable to establish an eBGP session using their loopback interfaces. Both routers logged `Active open failed - no route to peer`.
2. The BGP configurations showed that each router was using its loopback as the update source and had the correct-looking remote AS statement.
3. The OSPF routing tables shown in the report actually contained routes to the remote loopbacks: ASBR2 had an OSPF inter-area route to `6.6.6.6/32`, and R1 had an OSPF route to `2.2.2.2/32`.
4. The loopbacks were assigned to different OSPF areas. This is not inherently an error: OSPF can provide reachability between loopbacks in different areas. The `O IA` route on ASBR2 demonstrates that the route to `6.6.6.6` was learned as an inter-area route.
5. The BGP neighbor configurations did not include `ebgp-multihop` or `disable-connected-check`. For eBGP peering between loopbacks reached through the OSPF network, the directly-connected eBGP assumption must be addressed; `ebgp-multihop` is the usual approach.
6. Both routers were configured with `neighbor <peer-loopback> ebgp-multihop 2`. The report states that peering then succeeded

## 1. PROBLEM DESCRIPTION

ASBR2 and R1 could not establish an eBGP peering session using their loopback interfaces.

The BGP logs on both routers reported an active connection attempt failing with `no route to peer`.

### ASBR2

```cisco
ASBR2#show logging | include BGP
*Nov 15 02:24:04.098: BGP: 6.6.6.6 Active open failed - no route to peer, open active delayed 10240ms (35000ms max, 60% jitter)
```

### R1

```cisco
Router#show logging | include BGP
*Nov 15 02:26:31.254: BGP: 2.2.2.2 Active open failed - no route to peer, open active delayed 7168ms (35000ms max, 60% jitter)
```

These messages indicate that the routers' BGP TCP connection attempts were failing. The log message alone does not establish the exact cause; the underlying IP reachability and BGP neighbor configuration must be checked.

## 2. TROUBLESHOOTING METHODOLOGY

### 2.1. Check reachability to the remote loopbacks

The first step was to inspect the routing tables on both routers to determine whether OSPF had installed routes to the remote BGP peer addresses.

#### ASBR2

```cisco
ASBR2#show ip route

Gateway of last resort is not set

2.0.0.0/32 is subnetted, 1 subnets
C        2.2.2.2 is directly connected, Loopback2

6.0.0.0/32 is subnetted, 1 subnets
O IA     6.6.6.6 [110/11] via 11.0.0.2, 04:34:53, Ethernet0/3
                 [110/11] via 10.0.0.2, 04:35:03, Ethernet0/2
```

ASBR2 had an OSPF inter-area route to R1's loopback address, `6.6.6.6/32`, with two equal-cost next hops.

#### R1

```cisco
Router#show ip route

Gateway of last resort is not set

2.0.0.0/32 is subnetted, 1 subnets
O        2.2.2.2 [110/11] via 11.0.0.1, 04:36:17, Ethernet0/3
                 [110/11] via 10.0.0.1, 04:36:27, Ethernet0/1

6.0.0.0/32 is subnetted, 1 subnets
C        6.6.6.6 is directly connected, Loopback6
```

R1 also had an OSPF route to ASBR2's loopback address, `2.2.2.2/32`.

**Technical interpretation:** The routing-table outputs shown in the report do not support the conclusion that the routers had failed to learn each other's loopback routes. Both remote `/32` routes were present. In particular, `O IA` means an OSPF inter-area route; it is still a valid route that can provide IP reachability.

The absence of a default route is not relevant here because each router had a more specific route to the remote loopback.


### 2.2. Inspect the BGP neighbor configuration

The BGP configuration was checked on both routers.

#### ASBR2

```cisco
ASBR2#show running-config | section bgp
router bgp 50
 bgp log-neighbor-changes
 neighbor 6.6.6.6 remote-as 10
 neighbor 6.6.6.6 update-source Loopback2
```

#### R1

```cisco
Router#show running-config | section bgp
router bgp 10
 bgp log-neighbor-changes
 neighbor 2.2.2.2 remote-as 50
 neighbor 2.2.2.2 update-source Loopback6
```

The configurations showed:

- ASBR2 was in AS 50 and configured R1's loopback `6.6.6.6` as an eBGP neighbor in AS 10.
- R1 was in AS 10 and configured ASBR2's loopback `2.2.2.2` as an eBGP neighbor in AS 50.
- Both routers used their respective loopbacks as the BGP update source.
- Neither configuration shown included `ebgp-multihop` or `disable-connected-check`.

For eBGP peers connected through an underlying routed network, the default eBGP behavior assumes a directly connected peer and uses a TTL of 1. Loopback-to-loopback peering across intervening routers therefore normally requires `ebgp-multihop` (or an appropriate alternative design).


## 3. SOLUTION

### 3.1. Change R1's loopback OSPF area

OSPF was still functional but was unnecessarilly segmented to different areas and the design drifted from the planned. So R1's loopback correct area was assigned

```cisco
Router(config)#interface loopback 6
Router(config-if)#ip ospf 1 area 1
```

This made the loopback's OSPF area consistent with ASBR2's Loopback2. As explained above, matching the areas is not inherently required for inter-loopback reachability; the change should be understood as a topology adjustment made in this lab, rather than a proven requirement for eBGP loopback peering.

### 3.2. Configure eBGP multihop on both routers

The routers were then configured to allow eBGP packets to traverse more than one IP hop.

#### ASBR2

```cisco
ASBR2(config)#router bgp 50
ASBR2(config-router)#neighbor 6.6.6.6 ebgp-multihop 2
```

#### R1

```cisco
Router(config)#router bgp 10
Router(config-router)#neighbor 2.2.2.2 ebgp-multihop 2
```

The `ebgp-multihop 2` setting raises the permitted TTL for packets sent to the eBGP neighbor to 2 hops. The value must be sufficient for the actual routed path between the peers. If the path requires more than two hops, a higher value is necessary.

This command is the relevant BGP configuration change for loopback-based eBGP peering over an intervening routed network. It addresses the default single-hop eBGP behavior

## 4. VERIFICATION

```show ip bgp summary``` was used on both routers to check if peering was sucessful

#### ASBR2
```cisco
ASBR2#sh ip bgp summary 
BGP router identifier 2.2.2.2, local AS number 50
BGP table version is 11, main routing table version 11
4 network entries using 576 bytes of memory
8 path entries using 672 bytes of memory
4/2 BGP path/bestpath attribute entries using 640 bytes of memory
4 BGP AS-PATH entries using 112 bytes of memory
0 BGP route-map cache entries using 0 bytes of memory
0 BGP filter-list cache entries using 0 bytes of memory
BGP using 2000 total bytes of memory
BGP activity 6/2 prefixes, 12/4 paths, scan interval 60 secs

Neighbor        V           AS MsgRcvd MsgSent   TblVer  InQ OutQ Up/Down  State/Pfx
Rcd
1.1.1.1         4           40       0       0        1    0    0 never    Active
5.5.5.5         4           20      68      69       11    0    0 00:58:07        4
6.6.6.6         4           10      69      69       11    0    0 00:58:00        4
```

The Active shown in State/Pfx indicates the peering was successfuly stablished.

Furthermore, the pings with their loopbacks as sources were successful:

#### ASBR2
```cisco
ASBR2#ping 6.6.6.6 source 2.2.2.2
Type escape sequence to abort.
Sending 5, 100-byte ICMP Echos to 6.6.6.6, timeout is 2 seconds:
Packet sent with a source address of 2.2.2.2 
!!!!!
Success rate is 100 percent (5/5), round-trip min/avg/max = 1/1/2 ms
```

#### R1
```cisco
Router#ping 2.2.2.2 source 6.6.6.6
Type escape sequence to abort.
Sending 5, 100-byte ICMP Echos to 2.2.2.2, timeout is 2 seconds:
Packet sent with a source address of 6.6.6.6 
!!!!!
Success rate is 100 percent (5/5), round-trip min/avg/max = 1/1/2 ms
```

## 5. ROOT CAUSE AND TECHNICAL ASSESSMENT

The configuration shown lacked `ebgp-multihop` even though the eBGP peers were configured using loopback addresses reached through the routed network. Adding `ebgp-multihop 2` on both routers was the relevant BGP change to restore the session.

