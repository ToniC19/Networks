# BGP Connectivity Failure — Troubleshooting Report

## 1. Summary

1. The topology was initially working, but communication between PCs failed after the BGP adjacency between ASBR1 and ASBR2 was shut down to test the alternate path.
2. The initial traceroute showed that packets reached VLAN 30's default gateway, ASBR1 (`172.17.0.254`), which returned an ICMP Host Unreachable message.
3. `show ip route bgp` and `show ip bgp` on ASBR1 showed that no remote destination routes had been learned.
4. The eBGP adjacency between ASBR1 and ASBR3 was verified as Established, but this did not mean the required routes were being propagated.
5. Inspection of ASBR3's BGP routes showed that the destination networks were missing. `show ip bgp neighbors 4.4.4.4` returned `% No such neighbor`.
6. The BGP configurations on ASBR3 and ASBR4 revealed that the iBGP neighbor relationship between them had not been configured.
7. The missing iBGP neighbor statements were added on both routers, using their respective loopback interfaces as the update sources.
8. The BGP adjacency came up, and ASBR1 learned `192.168.0.0/24` and `192.168.1.0/24` through ASBR3.
9. The final traceroute reached the destination, and the subsequent ping test received five successful replies.


## 2. Problem Description

The network topology was initially operating normally, and PCs at opposite ends of the topology could successfully ping each other.

To test the alternate BGP path through ASBR5, ASBR4, and ASBR3, the BGP adjacency between ASBR1 and ASBR2 was administratively shut down. After this change, PCs could no longer communicate across the network.

The objective was to identify why the alternate BGP path was not providing reachability.

## 3. Troubleshooting Methodology

### 3.1. Trace the Traffic Path from VPC11

The first step was to run a traceroute from VPC11 toward the remote host, 192.168.0.1.

**VPC11**
```text
VPC11> trace 192.168.0.1 -P 1
trace to 192.168.0.1, 8 hops max (ICMP), press Ctrl+C to stop
 1   172.17.0.254   0.698 ms  0.396 ms  0.378 ms
 2   *172.17.0.254   0.466 ms (ICMP type:3, code:1, Destination host unreachable)  *
```

The first hop successfully reached `172.17.0.254`, which is VLAN 30's default gateway (ASBR1).

The second probe received an ICMP Destination Unreachable message, type 3, code 1 (Host Unreachable), from the same gateway.

**Finding:** Traffic was reaching ASBR1. ASBR1 was unable to forward the packet toward the destination and was returning a Host Unreachable message. The next step was therefore to inspect ASBR1's routing information.

### 3.2. Check Whether ASBR1 Has Routes Learned Through BGP

**ASBR1**

First, the BGP routes installed in the routing table were checked:

```cisco
ASBR1#show ip route bgp

Gateway of last resort is not set
```

The command displayed no BGP-learned routes.

The BGP table was then inspected:

```cisco
ASBR1#show ip bgp

BGP table version is 3, local router ID is 1.1.1.1

     Network          Next Hop            Metric LocPrf Weight Path
*>   172.17.0.0/24    0.0.0.0                  0         32768 i
*>   172.18.0.0/24    0.0.0.0                  0         32768 i
```

The BGP table contained only the two locally originated networks shown above. No remote destination prefixes were present.

**Finding:** ASBR1 had no BGP-learned routes to the remote networks. This explained why it could not forward traffic toward the destination.

### 3.3. Verify the BGP Adjacency Between ASBR1 and ASBR3

Since ASBR1 was expected to use ASBR3 as part of the alternate path, the BGP neighbor relationship was checked.

**ASBR1**
```cisco
ASBR1#show ip bgp neighbors 3.3.3.3

BGP neighbor is 3.3.3.3,  remote AS 30, external link
  BGP version 4, remote router ID 3.3.3.3
  BGP state = Established, up for 00:30:57
  Last read 00:00:06, last write 00:00:55, hold time is 180, keepalive interval is 6
 0 seconds
  Neighbor sessions:
    1 active, is not multisession capable (disabled)
  Neighbor capabilities:
    Route refresh: advertised and received(new)
    Four-octets ASN Capability: advertised and received
    Address family IPv4 Unicast: advertised and received
    Enhanced Refresh Capability: advertised and received
    Multisession Capability:
    Stateful switchover support enabled: NO for session 1
  Message statistics:
    InQ depth is 0
    OutQ depth is 0
```

The BGP state was `Established`, confirming that the eBGP session between ASBR1 and ASBR3 was operational.

However, an Established BGP session does not automatically guarantee that the expected prefixes are being exchanged. The routing information on ASBR3 also needed to be checked.

### 3.4. Inspect ASBR3's BGP Routes

**ASBR3**
```cisco
ASBR3#show ip route bgp

Gateway of last resort is not set

      172.17.0.0/24 is subnetted, 1 subnets
B        172.17.0.0 [20/0] via 1.1.1.1, 00:32:26
      172.18.0.0/24 is subnetted, 1 subnets
B        172.18.0.0 [20/0] via 1.1.1.1, 00:32:26
```

ASBR3 had learned the source-side networks, `172.17.0.0/24` and `172.18.0.0/24`, from ASBR1.

However, the expected destination networks, `192.168.0.0/24` and `192.168.1.0/24`, were not present in this output.

The next step was to verify whether ASBR3 had an iBGP adjacency with ASBR4, which was part of the intended alternate path.

```cisco
ASBR3#show ip bgp neighbors 4.4.4.4
% No such neighbor
```

**Finding:** ASBR3 did not have a BGP neighbor entry for ASBR4. The configuration on both routers was inspected to identify the missing peer configuration.

### 3.5. Inspect the BGP Configuration on ASBR3 and ASBR4

**ASBR3**
```cisco
ASBR3#show running-config | section bgp

router bgp 30
 bgp log-neighbor-changes
 neighbor 1.1.1.1 remote-as 40
 neighbor 1.1.1.1 ebgp-multihop 2
 neighbor 1.1.1.1 update-source Loopback3
```

ASBR3 had its eBGP neighbor configuration toward ASBR1, but no neighbor statement for ASBR4.

**ASBR4**
```cisco
ASBR4#show running-config | section bgp

router bgp 30
 bgp log-neighbor-changes
 neighbor 5.5.5.5 remote-as 20
 neighbor 5.5.5.5 ebgp-multihop 2
 neighbor 5.5.5.5 update-source Loopback4
```

ASBR4 had its eBGP neighbor configuration toward ASBR5, but no neighbor statement for ASBR3.

**Root cause identified:** The iBGP peering between ASBR3 and ASBR4 had not been configured. Consequently, the BGP routes needed to use the alternate path could not be exchanged across this part of the topology.

## 4. Solution

The missing iBGP neighbor configuration was added to both ASBR3 and ASBR4. Both routers were configured to establish the session using their respective loopback interfaces.

**ASBR3**
```cisco
ASBR3(config-router)#neighbor 4.4.4.4 remote-as 30
ASBR3(config-router)#neighbor 4.4.4.4 update-source loopback 3
```

**ASBR4**
```cisco
ASBR4(config-router)#neighbor 3.3.3.3 remote-as 30
ASBR4(config-router)#neighbor 3.3.3.3 update-source loopback 4
```

After the configuration was applied, ASBR4 reported that the BGP adjacency with ASBR3 had come up:

```text
*Nov 15 21:12:20.601: %BGP-5-ADJCHANGE: neighbor 3.3.3.3 Up
```

### 4.1. Verify BGP Route Propagation on ASBR1

After the iBGP session was established, the BGP routing table on ASBR1 was checked again.

**ASBR1**
```cisco
ASBR1#show ip route bgp

Gateway of last resort is not set

B     192.168.0.0/24 [20/0] via 3.3.3.3, 00:01:02
B     192.168.1.0/24 [20/0] via 3.3.3.3, 00:01:02
```

ASBR1 now had BGP routes to both remote networks, `192.168.0.0/24` and `192.168.1.0/24`, with ASBR3 (`3.3.3.3`) as the next hop.

This confirmed that the previously missing destination routes had become available to ASBR1.

### 4.2. Verify End-to-End Connectivity

A traceroute was performed again from VPC11 toward `192.168.0.1`.

**VPC11**
```text
VPC11> trace 192.168.0.1
trace to 192.168.0.1, 8 hops max, press Ctrl+C to stop
 1   172.17.0.254   1.037 ms  0.388 ms  0.285 ms
 2   10.0.0.22      0.889 ms  0.395 ms  0.640 ms
 3   10.0.0.10      1.587 ms  0.941 ms  1.302 ms
 4   10.0.0.13      2.180 ms  0.770 ms  0.710 ms
 5   11.0.0.18      2.095 ms  1.080 ms  0.827 ms
 6   *192.168.0.1   26.400 ms (ICMP type:3, code:3, Destination port unreachable)
```

The traceroute reached the destination host, `192.168.0.1`. The final ICMP response was type 3, code 3 (Destination Port Unreachable).

This response is commonly seen with UDP-based traceroute when the probe reaches the destination host and the destination UDP port is not in use. It is different from the earlier Host Unreachable response generated by ASBR1. The exact interpretation depends on the probe type used by the traceroute implementation.

A ping test was then performed to confirm end-to-end IP reachability:

```text
VPC11> ping 192.168.0.1

84 bytes from 192.168.0.1 icmp_seq=1 ttl=59 time=4.158 ms
84 bytes from 192.168.0.1 icmp_seq=2 ttl=59 time=2.555 ms
84 bytes from 192.168.0.1 icmp_seq=3 ttl=59 time=2.018 ms
84 bytes from 192.168.0.1 icmp_seq=4 ttl=59 time=2.497 ms
84 bytes from 192.168.0.1 icmp_seq=5 ttl=59 time=7.174 ms
```

All five ping requests received replies, confirming successful end-to-end IP connectivity.


## Final Outcome

The connectivity failure was caused by the missing iBGP peering configuration between ASBR3 and ASBR4. Without this session, the required destination prefixes were not propagated through the intended alternate BGP path.

After configuring the iBGP neighbors, the adjacency was established, the destination routes appeared in ASBR1's BGP routing table, and end-to-end connectivity was restored.

The final ping test confirmed successful IP connectivity to `192.168.0.1`.
