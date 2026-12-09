# ISP1 Cannot Ping Hosts in VLAN 10

## SUMMARY

1. ISP1 was able to reach hosts in VLAN 20 and VLAN 30, but ICMP requests to VLAN 10 hosts failed.
2. ISP1's routing table contained a valid BGP route to VLAN 10, pointing to R2 through next hop `3.3.3.3`.
3. Further investigation revealed that R2 had a Policy-Based Routing (PBR) configuration applied to interface Ethernet0/2, directing selected traffic toward ISP2.
4. Traceroute tests confirmed that traffic originating from VLAN 10 and destined for ISP1's loopback address (`1.1.1.1`) was being forwarded to ISP2.
5. This resulted in asymmetric routing: ICMP requests from ISP1 reached VLAN 10, but the corresponding replies were policy-routed toward ISP2 instead of returning through ISP1.
6. The issue was addressed by adding a more specific PBR condition at R2, ensuring that ICMP traffic from VLAN 10 destined for ISP1's loopback address was forwarded through ISP1.

## 1. PROBLEM DESCRIPTION

ISP1 was able to reach hosts in VLAN 20 and VLAN 30, but was unable to ping hosts in VLAN 10.

The following tests were performed directly from ISP1:

#### ISP1

```cisco
ISP1#ping 192.168.1.1
Type escape sequence to abort.
Sending 5, 100-byte ICMP Echos to 192.168.1.1, timeout is 2 seconds:
!!!!!
Success rate is 100 percent (5/5), round-trip min/avg/max = 1/2/3 ms

ISP1#ping 192.168.2.1
Type escape sequence to abort.
Sending 5, 100-byte ICMP Echos to 192.168.2.1, timeout is 2 seconds:
!!!!!
Success rate is 100 percent (5/5), round-trip min/avg/max = 1/1/3 ms

ISP1#ping 192.168.0.1
Type escape sequence to abort.
Sending 5, 100-byte ICMP Echos to 192.168.0.1, timeout is 2 seconds:
.....
Success rate is 0 percent (0/5)
```

The results indicated that the connectivity problem was specific to VLAN 10, suggesting a possible routing or forwarding issue affecting traffic between ISP1 and that subnet.

## 2. TROUBLESHOOTING METHODOLOGY

### 2.1. CHECK ISP1'S ROUTE TO VLAN 10

The first step was to verify whether ISP1 had a valid route to the affected subnet.

#### ISP1

```cisco
ISP1#show ip route 192.168.0.0
Routing entry for 192.168.0.0/24
  Known via "bgp 10", distance 20, metric 20
  Tag 30, type external
  Last update from 3.3.3.3 00:30:04 ago
  Routing Descriptor Blocks:
  * 3.3.3.3, from 3.3.3.3, 00:30:04 ago
      Route metric is 20, traffic share count is 1
      AS Hops 1
      Route tag 30
      MPLS label: none
```

The BGP routing table was also inspected to compare the routes to the three internal VLANs.

```cisco
ISP1#show ip route bgp
Codes: L - local, C - connected, S - static, R - RIP, M - mobile, B - BGP
       D - EIGRP, EX - EIGRP external, O - OSPF, IA - OSPF inter area
       N1 - OSPF NSSA external type 1, N2 - OSPF NSSA external type 2
       E1 - OSPF external type 1, E2 - OSPF external type 2
       i - IS-IS, su - IS-IS summary, L1 - IS-IS level-1, L2 - IS-IS level-2
       ia - IS-IS inter area, * - candidate default, U - per-user static route
       o - ODR, P - periodic downloaded static route, H - NHRP, l - LISP
       a - application route
       + - replicated route, % - next hop override, p - overrides from PfR

Gateway of last resort is 192.168.15.1 to network 0.0.0.0

      4.0.0.0/32 is subnetted, 1 subnets
B        4.4.4.4 [20/11] via 3.3.3.3, 00:31:26
B     192.168.0.0/24 [20/20] via 3.3.3.3, 00:31:26
B     192.168.1.0/24 [20/20] via 3.3.3.3, 00:31:26
B     192.168.2.0/24 [20/20] via 3.3.3.3, 00:31:26
```

ISP1 had valid BGP routes to all three VLANs, including VLAN 10 (`192.168.0.0/24`). The route to VLAN 10 pointed to next hop `3.3.3.3`, with an administrative distance of 20.

Therefore, the absence of a route to the destination was ruled out. Attention shifted toward the possibility of an asymmetric return path.

### 2.2. CHECK VLAN 10 REACHABILITY TO ISP1

The next step was to test connectivity from a host within VLAN 10 toward ISP1's loopback address.

```cisco
VPC1> ping 1.1.1.1

84 bytes from 1.1.1.1 icmp_seq=1 ttl=54 time=42.221 ms
84 bytes from 1.1.1.1 icmp_seq=2 ttl=54 time=38.000 ms
84 bytes from 1.1.1.1 icmp_seq=3 ttl=54 time=37.408 ms
84 bytes from 1.1.1.1 icmp_seq=4 ttl=54 time=6.972 ms
84 bytes from 1.1.1.1 icmp_seq=5 ttl=54 time=7.734 ms
```

The host in VLAN 10 was able to reach `1.1.1.1`, despite ISP1 being unable to ping the host.

This result suggested that the two directions of communication might be following different paths. However, a successful ping alone did not establish that the responding device was ISP1, since `1.1.1.1` is also associated with Cloudflare's public DNS service.

Consequently, the routing path had to be investigated further.

### 2.3. CHECK R2'S ROUTING CONFIGURATION

Since R2 acts as the ASBR for the AS containing VLAN 10, its routing configuration was inspected to understand how traffic was being forwarded.

Particular attention was given to the route toward `1.1.1.1`, ISP1's loopback address.

#### R2

```cisco
R2#show ip route 1.1.1.1
Routing entry for 1.1.1.1/32
  Known via "static", distance 1, metric 0
  Routing Descriptor Blocks:
  * 20.20.20.1
      Route metric is 0, traffic share count is 1
```

R2 had a valid static route to `1.1.1.1`, pointing to `20.20.20.1`, ISP1's adjacent interface.

This was consistent with the expected routing configuration, particularly because the BGP peering session was established using ISP1's loopback address as its source.

However, the presence of a valid route in the RIB does not necessarily mean that all packets will follow it. Policy-Based Routing can override normal destination-based routing decisions.

Therefore, R2's interface and route-map configurations were inspected.

#### R2

```cisco
interface Ethernet0/2
 ip address 10.0.0.1 255.255.255.252
 ip policy route-map VLAN10_ISP2
 ip ospf 1 area 1
 duplex auto

route-map VLAN10_ISP2 permit 10
 match ip address 1
 set ip next-hop 30.30.30.1
```

**Problem identified:**

R2 had a PBR policy applied to Ethernet0/2, which was directing matching packets toward ISP2 through next hop `30.30.30.1`.

Since PBR is evaluated on packets entering the interface where the policy is applied, this configuration also affected ICMP replies originating from VLAN 10 and entering R2 through Ethernet0/2.

Consequently, when ISP1 sent an ICMP Echo Request to a host in VLAN 10, the request could reach its destination through the normal routing process. However, the corresponding Echo Reply was matched by the PBR policy and forwarded toward ISP2 instead of following the normal route back to ISP1.

This explained the asymmetric routing behavior.

The following traceroute was performed from VLAN 10 to ISP1's loopback address to confirm the forwarding path.

#### VPC1

```cisco
VPC1> trace 1.1.1.1
trace to 1.1.1.1, 8 hops max, press Ctrl+C to stop
 1   192.168.0.254   1.451 ms  1.411 ms  2.321 ms
 2   10.0.0.1        2.011 ms  1.546 ms  1.257 ms
 3   30.30.30.1      1.222 ms  1.201 ms  1.409 ms
 4   192.168.15.1    27.130 ms  4.007 ms  3.628 ms
 5   10.3.14.251     5.978 ms  *  *
 6   152.255.181.9   7.984 ms  8.197 ms  7.022 ms
```

The traceroute confirmed that traffic originating from VLAN 10 and destined for `1.1.1.1` was forwarded through ISP2.

The third hop, `30.30.30.1`, corresponded to ISP2's next-hop address configured in the route-map. The subsequent hops also indicated that traffic was being forwarded toward the external network rather than ISP1.

This provided evidence that the PBR configuration was overriding R2's normal routing decision for the affected traffic.

## 3. SOLUTION

The root of the problem was the PBR policy applied to R2's Ethernet0/2 interface.

The policy was intended to direct VLAN 10 traffic toward ISP2. However, it also affected ICMP Echo Replies destined for ISP1, causing them to follow the ISP2 path instead of returning through ISP1.

This resulted in asymmetric routing and prevented ISP1 from receiving the expected ICMP replies.

Additional traceroute tests from VLAN 20 and VLAN 30 were performed to compare their forwarding behavior.

#### VLAN 20

```cisco
VPC2> trace 1.1.1.1
trace to 1.1.1.1, 8 hops max, press Ctrl+C to stop
 1   192.168.1.254   0.706 ms  0.763 ms  0.856 ms
 2   10.0.0.1        1.361 ms  1.452 ms  1.447 ms
 3   *20.20.20.1     1.979 ms (ICMP type:3, code:3, Destination port unreachable)
```

#### VLAN 30

```cisco
VPC3> trace 1.1.1.1
trace to 1.1.1.1, 8 hops max, press Ctrl+C to stop
 1   192.168.2.254   1.468 ms  1.202 ms  2.605 ms
 2   10.0.0.1        1.748 ms  1.930 ms  1.463 ms
 3   *20.20.20.1     2.900 ms (ICMP type:3, code:3, Destination port unreachable)  *
```

Unlike VLAN 10, traffic from VLAN 20 and VLAN 30 was directed toward ISP1.

The traceroute results supported the conclusion that the PBR policy applied to VLAN 10 was responsible for the different forwarding behavior.

Two possible approaches could address the problem:

- Configure an appropriate route on ISP2 to provide reachability toward ISP1, allowing the return traffic to follow the ISP2 path.
- Modify the PBR configuration on R2 to exclude traffic destined for ISP1 from the existing ISP2 forwarding policy.

The second approach was selected because it allowed the existing traffic-engineering policy to remain in place while providing an exception for the affected ICMP traffic.

**Important consideration — IP address conflict:**

There is an additional issue involving the use of `1.1.1.1` as ISP1's loopback address.

Since `1.1.1.1` is also a public Cloudflare DNS address, using it as an internal loopback address introduces an address conflict. Traffic destined for this address may be interpreted as traffic toward either ISP1 or Cloudflare, depending on the routing path.

The existing PBR configuration also meant that hosts in VLAN 10 could reach the external Cloudflare service through ISP2, while the other VLANs were directed toward ISP1.

Since Cloudflare connectivity is outside the scope of this lab, the proposed PBR exception was considered sufficient for the immediate troubleshooting objective.

Nevertheless, a better long-term approach would be to assign ISP1 a loopback address that does not conflict with a publicly used address and update the relevant routing configurations accordingly.

### 3.1. MODIFY THE ROUTE-MAP ON R2

An extended ACL was created to identify ICMP traffic originating from VLAN 10 and destined for ISP1's loopback address.

A new route-map entry was then configured to match this traffic and recursively resolve ISP1's next hop.

#### R2

```cisco
R2(config)#ip access-list extended VLAN10_ICMP
R2(config-ext-nacl)#10 permit icmp 192.168.0.0 0.0.0.255 host 1.1.1.1

R2(config)#route-map VLAN10_ISP2 permit 10
R2(config-route-map)#match ip address VLAN10_ICMP
R2(config-route-map)#set ip next-hop recursive 1.1.1.1
```

The new route-map entry identifies ICMP packets sourced from VLAN 10 and destined for `1.1.1.1`, directing them toward ISP1 through recursive next-hop resolution.

The new entry was assigned a lower sequence number than the pre-existing general ISP2 policy, ensuring that the more specific condition would be evaluated first.

Traffic that does not match this entry can continue to be processed by the subsequent route-map entries, preserving the original ISP2 forwarding policy.

## 4. VERIFICATION

The following tests should be performed after implementing the PBR modification.

### 4.1. VERIFY CONNECTIVITY FROM ISP1

#### ISP1

```cisco
ISP1#ping 192.168.0.1
```

Expected result: successful ICMP replies from the VLAN 10 host, confirming that the return traffic is reaching ISP1.

### 4.2. VERIFY THE FORWARDING PATH FROM VLAN 10

#### VPC1

```cisco
VPC1> trace 1.1.1.1
```

Expected result: the traffic should follow the ISP1 path rather than being forwarded to ISP2.

### 4.3. VERIFY THE ROUTE-MAP CONFIGURATION

#### R2

```cisco
R2#show route-map VLAN10_ISP2
R2#show ip policy
R2#show access-lists VLAN10_ICMP
```

These commands allow verification of the route-map entries, the interface to which PBR is applied, and the ACL matching behavior.

## 5. ROOT CAUSE AND TECHNICAL ASSESSMENT

The root cause was an overly broad Policy-Based Routing configuration on R2.

The route-map applied to Ethernet0/2 directed matching traffic toward ISP2 without accounting for ICMP replies that needed to return through ISP1.

Although ISP1 had a valid BGP route to VLAN 10, and R2 had a valid static route to ISP1's loopback address, PBR overrode normal destination-based routing for the affected packets.

The resulting asymmetric routing prevented ISP1 from receiving the ICMP Echo Replies generated by VLAN 10 hosts.

The issue was addressed by introducing a more specific route-map condition that directed the affected ICMP traffic toward ISP1 while preserving the existing ISP2 forwarding policy.

**Technical lessons:**

- A valid route in the RIB does not guarantee that packets will follow it when PBR is configured.
- PBR is evaluated on packets entering an interface where an `ip policy` is applied.
- Routing decisions must account for both forward and return paths, especially when implementing traffic engineering or multiple ISP connections.
- More specific route-map entries should be evaluated before general forwarding policies when exceptions are required.
- Address planning matters: using publicly assigned IP addresses for internal loopbacks can introduce unexpected routing conflicts.
- Traceroute is a valuable troubleshooting tool for identifying unexpected forwarding paths and validating routing assumptions.
