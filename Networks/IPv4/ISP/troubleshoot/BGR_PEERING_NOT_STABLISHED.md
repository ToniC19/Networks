# BGP PEERING NOT ESTABLISHED

## SUMMARY

1. ISP1 (AS 10) and R2 (AS 30) were unable to establish an eBGP peering relationship through their respective Loopback1 interfaces.
2. Initial verification using `show ip bgp summary` showed that both routers had their neighbors configured, but the adjacency remained in the **Idle** state.
3. Routing table inspection confirmed that both routers had IP reachability to the remote loopback addresses, either through static routing or a default route.
4. ICMP connectivity tests were successful in both directions, indicating that basic IP connectivity was available.
5. Further investigation revealed that ISP1 had `ebgp-multihop 2` configured for R2, whereas R2 was missing the equivalent configuration for ISP1.
6. Configuring `ebgp-multihop 2` on R2 immediately established the BGP adjacency, confirming the missing multihop configuration as the root cause.

## 1. PROBLEM DESCRIPTION

ISP1 and R2 were unable to establish an eBGP peering relationship, even though their routing configurations and IP connectivity appeared to be correctly implemented.

The BGP session was intended to be established between their Loopback1 interfaces rather than directly connected physical interfaces.

The relevant addressing and autonomous system information was:

| Device | Local AS | BGP Neighbor | Remote AS |
|---|---:|---|---:|
| ISP1 | 10 | 3.3.3.3 | 30 |
| R2 | 30 | 1.1.1.1 | 10 |

Both routers were configured to use their Loopback1 interfaces as the source of their BGP connections through the `update-source` command.

Since the neighbors were not directly connected, additional eBGP configuration was necessary to accommodate the IP TTL requirements associated with establishing the TCP connection.

The objective of the troubleshooting process was to identify why the BGP session remained inactive despite apparent IP reachability between the routers.

## 2. TROUBLESHOOTING METHODOLOGY

### 2.1. CHECK IF BGP IS EVEN CONFIGURED

The first step was to inspect the BGP summary on both routers to determine whether the neighbor relationships had been configured and to identify their current operational states.

#### ISP1

```cisco
ISP1#show ip bgp summary
BGP router identifier 192.168.15.7, local AS number 10
BGP table version is 1, main routing table version 1

Neighbor        V           AS MsgRcvd MsgSent   TblVer  InQ OutQ Up/Down  State/P
fxRcd
3.3.3.3         4           30       0       0        1    0    0 never    Idle
```

#### R2

```cisco
R2(config)#do show ip bgp summary
BGP router identifier 30.30.30.2, local AS number 30
BGP table version is 1, main routing table version 1

Neighbor        V           AS MsgRcvd MsgSent   TblVer  InQ OutQ Up/Down  State/P
fxRcd
1.1.1.1         4           10       0       0        1    0    0 never    Idle
2.2.2.2         4           20      11      11        1    0    0 00:06:55
0
```

**Finding:**

Both routers had their respective BGP neighbor configurations in place. However, the adjacency between ISP1 and R2 was stuck in the **Idle** state.

The `Idle` state indicates that the BGP session has not successfully progressed to the TCP connection establishment and subsequent BGP negotiation stages.

Additionally, the `MsgRcvd` and `MsgSent` counters for the ISP1-R2 relationship were both zero, indicating that no BGP messages had been exchanged.

R2 also had another BGP neighbor (2.2.2.2, AS 20), which was operational. This helped establish that BGP was functioning on R2, although it did not rule out a problem specific to the ISP1 adjacency.

### 2.2. CHECK WHETHER THEY HAVE ROUTES TO EACH OTHER'S LOOPBACKS

Since the BGP peering was configured between loopback addresses, both routers needed IP reachability to their respective remote loopbacks.

Without a valid route to the destination address, the routers would not be able to establish the underlying TCP connection required by BGP.

#### ISP1

```cisco
ISP1#show ip route 3.3.3.3
Routing entry for 3.3.3.3/32
  Known via "static", distance 1, metric 0
  Routing Descriptor Blocks:
  * 20.20.20.2
      Route metric is 0, traffic share count is 1
```

The routing table showed that ISP1 had a static route to R2's loopback address (3.3.3.3/32), using 20.20.20.2 as its next hop.

#### R2

R2 had ISP1 configured as its gateway of last resort.

```cisco
R2#show ip route 0.0.0.0
Routing entry for 0.0.0.0/0, supernet
  Known via "static", distance 1, metric 0, candidate default path
  Routing Descriptor Blocks:
  * 20.20.20.1
      Route metric is 0, traffic share count is 1
```

This indicated that R2 would forward traffic destined for unknown networks through 20.20.20.1, allowing it to reach ISP1's loopback address (1.1.1.1), provided no more specific route took precedence.

**Finding:**

Both routers had routing information that allowed them to reach their respective BGP neighbor addresses.

ISP1 had an explicit static route to R2's loopback, while R2 relied on its default route, pointing towards ISP1.

To further validate IP connectivity, ICMP tests were performed in both directions.

#### ISP1

```cisco
ISP1#ping 3.3.3.3
Type escape sequence to abort.
Sending 5, 100-byte ICMP Echos to 3.3.3.3, timeout is 2 seconds:
!!!!!
Success rate is 100 percent (5/5), round-trip min/avg/max = 1/2/5 ms
```

#### R2

```cisco
R2#ping 1.1.1.1
Type escape sequence to abort.
Sending 5, 100-byte ICMP Echos to 1.1.1.1, timeout is 2 seconds:
!!!!!
Success rate is 100 percent (5/5), round-trip min/avg/max = 1/1/1 ms
```

Both tests were successful, demonstrating bidirectional IP connectivity between the loopback destinations.

It is worth noting that these ordinary ping tests demonstrate destination reachability, but do not necessarily verify that the packets use Loopback1 as their source interface. An extended ping specifying Loopback1 as the source could provide an additional validation.

### 2.3. CHECK OTHER FURTHER BGP CONFIGURATIONS

With basic IP connectivity confirmed, the investigation proceeded to the remaining BGP-specific configurations.

Because ISP1 and R2 were establishing an eBGP session through loopback interfaces, they were not directly connected BGP neighbors.

By default, eBGP uses an IP TTL of 1. Consequently, packets sent towards a non-directly connected neighbor may expire before reaching their destination.

The `ebgp-multihop` command increases the TTL limit used for the eBGP connection, allowing the establishment of sessions with neighbors located beyond a single IP hop.

Both routers therefore needed an appropriate multihop configuration for their respective neighbor relationships.

#### ISP1

```cisco
ISP1#show run | section bgp
router bgp 10
 bgp log-neighbor-changes
 neighbor 3.3.3.3 remote-as 30
 neighbor 3.3.3.3 ebgp-multihop 2
 neighbor 3.3.3.3 update-source Loopback1
```

**Finding:**

ISP1 had the required configuration:

- `remote-as 30` identified R2's autonomous system.
- `ebgp-multihop 2` increased the TTL limit to accommodate a neighbor beyond the directly connected network.
- `update-source Loopback1` instructed BGP to use Loopback1 as the source interface for the session.

Therefore, ISP1's neighbor configuration was consistent with the intended loopback-based eBGP peering.

#### R2

```cisco
R2#show run | section bgp
router bgp 30
 bgp log-neighbor-changes
 neighbor 1.1.1.1 remote-as 10
 neighbor 1.1.1.1 update-source Loopback1
 neighbor 2.2.2.2 remote-as 20
 neighbor 2.2.2.2 ebgp-multihop 2
 neighbor 2.2.2.2 update-source Loopback1
```

**Finding:**

R2 had the correct remote AS and update-source configurations for ISP1. However, the `ebgp-multihop` command was missing from the neighbor configuration for 1.1.1.1.

Interestingly, R2 had `ebgp-multihop 2` configured for its other eBGP neighbor (2.2.2.2), demonstrating that the feature was already being used on the router, but had not been configured for the ISP1 adjacency.

**Problem identified:**

The eBGP multihop configuration was inconsistent between the two peers.

ISP1 was configured to establish an eBGP session using a TTL of 2, whereas R2 retained the default eBGP TTL of 1.

Since the intended peering was established through loopback interfaces, R2's default TTL was insufficient for the required connection.

## 3. SOLUTION

The missing eBGP multihop configuration was added to R2's BGP neighbor configuration.

#### R2

```cisco
R2(config)#router bgp 30
R2(config-router)#neighbor 1.1.1.1 ebgp-multihop 2
R2(config-router)#
*Dec  5 16:50:53.084: %BGP-5-ADJCHANGE: neighbor 1.1.1.1 Up
```

Immediately after applying the configuration, R2 generated a BGP adjacency-change notification indicating that neighbor 1.1.1.1 had transitioned to the **Up** state.

This confirmed that the missing multihop configuration was responsible for preventing the establishment of the BGP session.

No changes to the existing static routes, default route, remote AS configuration, or update-source configuration were necessary.

## 4. ROOT CAUSE AND TECHNICAL ASSESSMENT

The root cause was an incomplete eBGP neighbor configuration on R2.

Both routers were configured to establish an eBGP session using their Loopback1 interfaces. However, only ISP1 had the `ebgp-multihop 2` command configured for this particular neighbor relationship.

By default, eBGP uses a TTL of 1. This behavior is suitable for directly connected eBGP neighbors, but it is insufficient when establishing a session with a remote loopback address across intermediate routing infrastructure.

The `ebgp-multihop` command increases the TTL limit of the outgoing eBGP connection packets, allowing them to traverse the required number of IP hops without being discarded due to TTL expiration.

Although ISP1 had this configuration in place, R2 did not. Consequently, the routers could successfully exchange ICMP packets but could not establish the required TCP connection for the BGP session.

Adding the missing command to R2 immediately resolved the issue:

```cisco
neighbor 1.1.1.1 ebgp-multihop 2
```

The subsequent `%BGP-5-ADJCHANGE` notification confirmed that the neighbor transitioned to the Up state.

**Technical assessment:**

This troubleshooting scenario demonstrates an important distinction between IP connectivity and BGP adjacency establishment.

Successful ICMP communication does not necessarily guarantee that a BGP session can be established. BGP has additional requirements, including TCP connectivity, matching neighbor configurations, correct autonomous system information, and appropriate TTL handling.

It also highlights the importance of inspecting both sides of a BGP relationship. A configuration that appears correct on one router does not guarantee that the remote peer has the corresponding settings.

**Lessons learned:**

- Always verify BGP neighbor states before investigating routing-table problems.
- Confirm bidirectional reachability between the addresses used for BGP peering.
- When using loopback interfaces for eBGP, pay particular attention to `update-source` and `ebgp-multihop`.
- Remember that eBGP multihop configuration is applied independently on each router.
- Use `show ip bgp neighbors` and `show running-config | section bgp` to investigate neighbor-specific configuration and operational details.
- Do not assume that successful ping tests guarantee successful TCP/BGP session establishment.

The issue was resolved without changing the underlying routing infrastructure, demonstrating that a seemingly minor neighbor-specific configuration omission can prevent an otherwise correctly routed eBGP relationship from becoming operational.