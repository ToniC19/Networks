# SW3 Ethernet0/1 Interface Down — Troubleshooting Report

## 1. Problem Description

SW3's Ethernet0/1 interface is connected to R1's Ethernet0/2, but the interface remains in a **down/down** state and is not forwarding user traffic.

The initial interface status on SW3 was checked with `show ip interface brief`:

**SW3**
```cisco
SW3#show ip interface brief

Interface              IP-Address      OK? Method Status                Protocol
Ethernet0/0            unassigned      YES unset  up                    up
Ethernet0/1            unassigned      YES unset  down                  down
Ethernet0/2            unassigned      YES unset  up                    up
Ethernet0/3            unassigned      YES unset  up                    up
Ethernet1/0            unassigned      YES unset  administratively down down
Ethernet1/1            unassigned      YES unset  up                    up
Ethernet1/2            unassigned      YES unset  administratively down down
Ethernet1/3            unassigned      YES unset  administratively down down
```

## 2. Troubleshooting Methodology

### 2.1. Check Neighbor Discovery and CDP Packet Flow

The first step was to check whether the devices could discover each other through CDP and whether CDP packets were being transmitted.

**SW3**
```cisco
SW3#show cdp neighbors

Capability Codes: R - Router, T - Trans Bridge, B - Source Route Bridge
                 S - Switch, H - Host, I - IGMP, r - Repeater, P - Phone,
                 D - Remote, C - CVTA, M - Two-port Mac Relay

Device ID        Local Intrfce     Holdtme    Capability  Platform  Port ID
DHCP             Eth 0/3           160        R B          Linux Uni Eth 0/0
SW2              Eth 1/1           170        R S I        Linux Uni Eth 1/1
R1               Eth 0/0           171        R S I        Linux Uni Eth 0/2

Total cdp entries displayed : 3
```

CDP packet debugging was then enabled, and the CDP advertisement timer was reduced to five seconds to make packet transmission easier to observe.

```cisco
SW3#debug cdp packets
CDP packet info debugging is on

SW3#configure terminal
SW3(config)#cdp timer 5

*Nov 13 15:04:31.617: CDP-PA: version 2 packet sent out on Ethernet0/2
*Nov 13 15:04:31.695: CDP-PA: version 2 packet sent out on Ethernet1/1
*Nov 13 15:04:31.745: CDP-PA: version 2 packet sent out on Ethernet0/3
```

The debug output did not show CDP advertisements being sent through Ethernet0/1.

**R1**

R1's interface status showed Ethernet0/2 as up/up:

```cisco
R1#show ip interface brief

Interface              IP-Address      OK? Method Status                Protocol
Ethernet0/0            unassigned      YES unset  up                    up
Ethernet0/1            unassigned      YES unset  up                    up
Ethernet0/2            unassigned      YES unset  up                    up
Ethernet0/3            unassigned      YES unset  up                    up
Ethernet1/0            unassigned      YES unset  up                    up
Ethernet1/1            unassigned      YES unset  up                    up
Ethernet1/2            unassigned      YES unset  administratively down down
Ethernet1/3            unassigned      YES unset  administratively down down
```

However, R1's CDP neighbor table did not list SW3:

```cisco
R1#show cdp neighbors

Capability Codes: R - Router, T - Trans Bridge, B - Source Route Bridge
                 S - Switch, H - Host, I - IGMP, r - Repeater, P - Phone,
                 D - Remote, C - CVTA, M - Two-port Mac Relay

Device ID        Local Intrfce     Holdtme    Capability  Platform  Port ID
SW1              Eth 0/0           130        R S I        Linux Uni Eth 0/1
SW2              Eth 0/1           132        R S I        Linux Uni Eth 0/1
BACKBONE1        Eth 0/3           150        R B          Linux Uni Eth 0/1
R2               Eth 1/0           157        R S I        Linux Uni Eth 1/0
R2               Eth 1/1           173        R S I        Linux Uni Eth 1/1

Total cdp entries displayed : 5
```

**Finding:** The expected SW3–R1 adjacency was not present in R1's CDP neighbor table, and SW3's CDP debug output did not show advertisements leaving Ethernet0/1. This was consistent with the interface's down/down state.

### 2.2. Inspect the Interface Status and Counters

The next step was to inspect SW3 Ethernet0/1 in more detail.

**SW3**
```cisco
SW3#show interface ethernet 0/1

Ethernet0/1 is down, line protocol is down (notconnect)
  Hardware is Ethernet, address is aabb.cc00.0310 (bia aabb.cc00.0310)
  MTU 1500 bytes, BW 10000 Kbit/sec, DLY 1000 usec,
     reliability 255/255, txload 1/255, rxload 1/255
  Encapsulation ARPA, loopback not set
  Keepalive set (10 sec)
  Auto-duplex, Auto-speed, media type is RJ45
  input flow-control is off, output flow-control is unsupported
  ARP type: ARPA, ARP Timeout 04:00:00
  Last input 01:57:16, output 01:57:11, output hang never
  Last clearing of "show interface" counters never
  Input queue: 0/2000/0/0 (size/max/drops/flushes); Total output drops: 0
  Queueing strategy: fifo
  Output queue: 0/0 (size/max)
  5 minute input rate 0 bits/sec, 0 packets/sec
  5 minute output rate 0 bits/sec, 0 packets/sec
     1600 packets input, 107352 bytes, 0 no buffer
     Received 1595 broadcasts (0 multicasts)
     0 runts, 0 giants, 0 throttles
     0 input errors, 0 CRC, 0 frame, 0 overrun, 0 ignored
     0 input packets with dribble condition detected
     411 packets output, 54130 bytes, 0 underruns
     0 output errors, 0 collisions, 0 interface resets
     0 unknown protocol drops
     0 babbles, 0 late collision, 0 deferred
     0 lost carrier, 0 no carrier
     0 output buffer failures, 0 output buffers swapped out
```

The interface was explicitly reporting `down, line protocol is down (notconnect)`. The counters showed packets had been recorded in the past, but the five-minute input and output rates were both zero. Since the counters had never been cleared, the packet totals alone did not establish that traffic was flowing while the interface was down.

At this point, a possible lab-emulation or virtual-link malfunction was suspected.

## 3. Solution

The cable connection was unplugged and plugged back in.

Immediately afterward, SW3 logged link-state changes:

**SW3**
```text
*Nov 13 15:24:00.939: %LINK-3-UPDOWN: Interface Ethernet0/1, changed state to up
*Nov 13 15:24:00.952: CDP-AD: Interface Ethernet0/1 coming up
*Nov 13 15:24:01.940: %LINEPROTO-5-UPDOWN: Line protocol on Interface Ethernet0/1, changed state to up
```

The interface status was checked again:

```cisco
SW3#show ip interface brief

Interface              IP-Address      OK? Method Status                Protocol
Ethernet0/0            unassigned      YES unset  up                    up
Ethernet0/1            unassigned      YES unset  up                    up
Ethernet0/2            unassigned      YES unset  up                    up
Ethernet0/3            unassigned      YES unset  up                    up
Ethernet1/0            unassigned      YES unset  administratively down down
Ethernet1/1            unassigned      YES unset  up                    up
Ethernet1/2            unassigned      YES unset  administratively down down
Ethernet1/3            unassigned      YES unset  administratively down down
```

Finally, CDP neighbor discovery was checked again:

```cisco
SW3#show cdp neighbors

Capability Codes: R - Router, T - Trans Bridge, B - Source Route Bridge
                 S - Switch, H - Host, I - IGMP, r - Repeater, P - Phone,
                 D - Remote, C - CVTA, M - Two-port Mac Relay

Device ID        Local Intrfce     Holdtme    Capability  Platform  Port ID
DHCP             Eth 0/3           167        R B          Linux Uni Eth 0/0
SW2              Eth 1/1           128        R S I        Linux Uni Eth 1/1
R2               Eth 0/0           132        R S I        Linux Uni Eth 0/2
R1               Eth 0/1           147        R S I        Linux Uni Eth 0/2

Total cdp entries displayed : 4
```

**Result:** Ethernet0/1 transitioned to up/up, and SW3 subsequently learned R1 as a CDP neighbor through Ethernet0/1. The link was restored after the cable was unplugged and reconnected.

## 4. Summary

1. SW3 and R1 were expected to be connected, but `show ip interface brief` showed SW3 Ethernet0/1 in a down/down state.
2. `show cdp neighbors` and `debug cdp packets` did not show the expected CDP adjacency or advertisements through SW3 Ethernet0/1.
3. `show interface ethernet 0/1` confirmed that the interface was down/notconnect. Historical packet counters were present, but the five-minute traffic rates were zero.
4. A possible virtual-lab link or emulation malfunction was suspected.
5. The cable was unplugged and plugged back in.
6. SW3 logged link and line-protocol transitions to up.
7. The interface reached an up/up state, and SW3 learned R1 as a CDP neighbor through Ethernet0/1.

## Final Outcome

The SW3–R1 link was restored after the cable connection was reseated. The available evidence confirms that the interface returned to an operational up/up state and that CDP neighbor discovery resumed. The exact underlying cause of the initial link failure was not established.
