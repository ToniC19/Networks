# Incorrect Root Port Selection for VLAN 10

## SUMMARY

1. SW2 was using Ethernet0/2 as its root port for VLAN 10, with a reported root path cost of 200, instead of Ethernet0/0, which was expected to provide the lower-cost path.
2. BPDU captures on SW2 indicated that Ethernet0/0 was not receiving the expected BPDUs from SW1; the captured frames were consistent with SW2's own BPDUs being present on that link.
3. Inspection of SW1's interface status confirmed that Ethernet0/0, the link facing SW2, was administratively or operationally down (`down/down`).
4. SW1's Ethernet0/0 was brought up using `no shutdown`.
5. After the link was restored, SW2 selected Ethernet0/0 as its root port for VLAN 10 and the root path cost decreased from 200 to 100.
6. The post-change STP output and BPDU capture confirmed that the expected link and root-port selection had been restored.

## 1. PROBLEM DESCRIPTION

SW2 was selecting Ethernet0/2 as its root port for VLAN 10, even though Ethernet0/0 was expected to provide the preferred path toward the root bridge (SW1). The STP output showed a root path cost of 200 via Ethernet0/2.

#### SW2
```cisco
VLAN0010
  Spanning tree enabled protocol rstp
  Root ID    Priority    32778
             Address     aabb.cc00.0100
             Cost        200
             Port        3 (Ethernet0/2)
             Hello Time   2 sec  Max Age 20 sec  Forward Delay 15 sec

  Bridge ID  Priority    32778  (priority 32768 sys-id-ext 10)
             Address     aabb.cc00.0300
             Hello Time   2 sec  Max Age 20 sec  Forward Delay 15 sec
             Aging Time  300 sec

Interface           Role Sts Cost      Prio.Nbr Type
------------------- ---- --- --------- -------- --------------------------------
Et0/0               Desg FWD 100       128.1    P2p
Et0/1               Desg FWD 100       128.2    P2p
Et0/2               Root FWD 100       128.3    P2p
```

The displayed root path cost of 200 indicated that SW2 was receiving the best root information through Ethernet0/2 at that time. Ethernet0/0 was not providing the expected superior root information, so further investigation was required.

## 2. TROUBLESHOOTING METHODOLOGY

On SW2, the received/transmitted BPDU traffic was examined using Wireshark on Ethernet0/0 and Ethernet0/2 to compare the STP information visible on the links.

On Ethernet0/0:
![alt text](image.png)

On Ethernet0/2:
![alt text](image-1.png)

The capture on Ethernet0/0 did not show the expected BPDU information from SW1. Frames carrying SW2's own Bridge ID were visible instead, which was consistent with SW2 not receiving the expected BPDUs from its neighbor on that link. A capture alone would not establish the physical or administrative state of the remote interface, so the link status was checked directly on SW1.

#### SW1
```cisco
SW1(config)#do sh ip inter br
Interface              IP-Address      OK? Method Status                Protocol
Ethernet0/0            unassigned      YES unset  down                  down
Ethernet0/1            unassigned      YES unset  up                    up
Ethernet0/2            unassigned      YES unset  up                    up
Ethernet0/3            unassigned      YES unset  up                    up
Ethernet1/0            unassigned      YES unset  down                  down
Ethernet1/1            unassigned      YES unset  down                  down
Ethernet1/2            unassigned      YES unset  down                  down
Ethernet1/3            unassigned      YES unset  down                  down
Ethernet2/0            unassigned      YES unset  down                  down
Ethernet2/1            unassigned      YES unset  down                  down
Ethernet2/2            unassigned      YES unset  down                  down
Ethernet2/3            unassigned      YES unset  down                  down
```

**Finding:** SW1's Ethernet0/0, the interface facing SW2, was down/down. This explained why the expected STP information was not being received over that link.

## 3. SOLUTION

Bring SW1's Ethernet0/0 interface up, then verify that the link and STP behavior recover.

#### SW1
```cisco
SW1(config)#interface ethernet 0/0
SW1(config-if)#no shutdown
```

## 4. VERIFICATION

After bringing SW1's Ethernet0/0 up, the STP state on SW2 was checked again.

#### SW2
```cisco
VLAN0010
  Spanning tree enabled protocol rstp
  Root ID    Priority    32778
             Address     aabb.cc00.0100
             Cost        100
             Port        1 (Ethernet0/0)
             Hello Time   2 sec  Max Age 20 sec  Forward Delay 15 sec

  Bridge ID  Priority    32778  (priority 32768 sys-id-ext 10)
             Address     aabb.cc00.0300
             Hello Time   2 sec  Max Age 20 sec  Forward Delay 15 sec
             Aging Time  300 sec

Interface           Role Sts Cost      Prio.Nbr Type
------------------- ---- --- --------- -------- --------------------------------
Et0/0               Root FWD 100       128.1    P2p
Et0/1               Desg FWD 100       128.2    P2p
Et0/2               Desg FWD 100       128.3    P2p
```

SW2 now selected Ethernet0/0 as its root port for VLAN 10, and the root path cost was 100 rather than 200. The Wireshark capture also showed the expected BPDU information from SW1 on the restored link:

![BPDU capture after link restoration](image-2.png)

This confirmed that the link was restored and that SW2 was receiving the expected STP information and selecting Ethernet0/0 as its root port.

## 5. ROOT CAUSE AND TECHNICAL ASSESSMENT

The root cause was SW1's Ethernet0/0 interface, which was down and therefore unable to provide the expected STP information to SW2 over the link. SW2 consequently selected Ethernet0/2 as its root port based on the root information it was receiving through the available path.

Once SW1's Ethernet0/0 was brought up, SW2 received the expected BPDUs over Ethernet0/0 and selected that interface as its root port. Its reported root path cost decreased from 200 to 100.

This troubleshooting exercise reinforces that STP root-port selection is based on the best received BPDU/root-path information, not simply on the number of physical links or hops. Root-port selection compares root bridge ID and root path cost first, followed by STP tie-breakers when necessary (including the upstream bridge ID, upstream port ID, and local port ID). An interface being up does not by itself guarantee that it will be selected as the root port; the BPDU information received on each candidate port determines the selection.
