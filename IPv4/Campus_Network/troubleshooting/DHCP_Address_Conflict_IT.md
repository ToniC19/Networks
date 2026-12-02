# DHCP Address Conflict: Unexcluded FHRP Router Interface Addresses

## SUMMARY

1. The DHCP server logged `%DHCPD-4-PING_CONFLICT` messages for addresses that it probed before offering them to clients.
2. The addresses reported in the logs were not present in the DHCP binding table.
3. Interface checks on the FHRP routers showed that the addresses were configured on router interfaces.
4. The DHCP server's configuration excluded the gateway addresses used in the DHCP pools, but did not exclude the other router interface addresses.
5. The missing exclusions were added to the DHCP server configuration.
6. The configuration was verified by checking the DHCP server's running configuration.

## 1. PROBLEM DESCRIPTION

The DHCP server logged the following message, indicating that its address-conflict detection process had detected a response when probing an address:

#### DHCP
```cisco
*Nov 22 16:11:22.891: %DHCPD-4-PING_CONFLICT: DHCP address conflict:  server pinged 
192.168.2.1.
```

The first step was to determine whether the reported address was already present in the DHCP server's binding table.

```cisco
DHCP#show ip dhcp binding 
Bindings from all pools not associated with VRF:
IP address          Client-ID/     Lease expiration        Type
    Hardware address/
    User name
192.168.0.2         0100.5079.6668.1a       Nov 23 2026 04:10 PM    Automatic
192.168.0.3         0100.5079.6668.19       Nov 23 2026 04:10 PM    Automatic
192.168.1.2         0100.5079.6668.13       Nov 23 2026 04:10 PM    Automatic
192.168.1.3         0100.5079.6668.18       Nov 23 2026 04:10 PM    Automatic
192.168.2.2         0100.5079.6668.12       Nov 23 2026 04:11 PM    Automatic
```

`192.168.2.1` was not listed in the DHCP binding table. This suggested that the address might be statically configured on a device rather than leased by this DHCP server. Given the network topology, one of the FHRP routers was a likely candidate.

## 2. TROUBLESHOOTING METHODOLOGY

### 2.1. CHECK THE FHRP ROUTERS' INTERFACE IP ADDRESSES

Since the address in question belonged to the IT subnet, R1—the backup FHRP router for that subnet, according to the topology—was checked first. R2's interface address for the IT subnet was `192.168.2.254`, as shown in the diagram.

#### R1
```cisco
R1#show ip inter brief | begin Vlan
Vlan10                 192.168.0.254   YES NVRAM  up                    up      
Vlan20                 192.168.1.254   YES NVRAM  up                    up      
Vlan30                 192.168.2.1     YES NVRAM  up                    up      
Vlan40                 192.168.3.1     YES NVRAM  up                    up      
```

**Finding:** `192.168.2.1` is configured on R1's Vlan30 interface. The DHCP server's log history was then reviewed to determine whether similar conflicts had occurred.

### 2.2. CHECK THE DHCP SERVER'S LOG HISTORY

#### DHCP
```cisco
DHCP#show logging | include address
*Nov 22 16:10:04.557: %DHCPD-4-PING_CONFLICT: DHCP address conflict:  server pinged 
192.168.0.1.
*Nov 22 16:10:32.094: %DHCPD-4-PING_CONFLICT: DHCP address conflict:  server pinged 
192.168.1.1.
*Nov 22 16:11:22.891: %DHCPD-4-PING_CONFLICT: DHCP address conflict:  server pinged 
192.168.2.1.
```

**Finding:** None of the addresses reported in these conflict messages appeared in the DHCP binding table. This reinforced the hypothesis that the addresses were configured outside the DHCP server's lease assignments, potentially on the gateway routers.

R2's interface addresses were checked next to compare both routers' configurations.

### 2.3. CHECK AND COMPARE THE FHRP ROUTERS' INTERFACE IP ADDRESSES

#### R2
```cisco
R2#show ip inter bri | begin Vlan
Vlan10                 192.168.0.1     YES NVRAM  up                    up      
Vlan20                 192.168.1.1     YES NVRAM  up                    up      
Vlan30                 192.168.2.254   YES NVRAM  up                    up      
Vlan40                 192.168.3.254   YES NVRAM  up                    up      
```

**Finding:** The addresses reported in the DHCP conflict logs were configured on the router interfaces: `192.168.0.1` and `192.168.1.1` on R2, and `192.168.2.1` on R1. The DHCP server's pool configuration was then checked to determine whether these addresses had been excluded from dynamic allocation.

### 2.4. CHECK THE DHCP SERVER'S EXCLUDED ADDRESSES AND POOLS

#### DHCP
```cisco
DHCP#show run | sec dhcp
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

**Finding:** The DHCP server had excluded the `.254` addresses, but the router interface addresses identified in the conflict logs (`192.168.0.1`, `192.168.1.1`, and `192.168.2.1`) were not excluded from the DHCP address ranges.

## 3. SOLUTION

The missing exclusions were configured on the DHCP server to prevent the router interface addresses from being dynamically assigned to clients.

#### DHCP
```cisco
DHCP(config)#ip dhcp excluded-address 192.168.0.1
DHCP(config)#ip dhcp excluded-address 192.168.1.1   
DHCP(config)#ip dhcp excluded-address 192.168.2.1
```

## 4. VERIFICATION

The DHCP server's running configuration was checked to verify that the exclusion statements had been added successfully.

#### DHCP
```cisco
DHCP#show run | sec dhcp
ip dhcp excluded-address 192.168.0.254
ip dhcp excluded-address 192.168.1.254
ip dhcp excluded-address 192.168.2.254
ip dhcp excluded-address 192.168.0.1
ip dhcp excluded-address 192.168.1.1
ip dhcp excluded-address 192.168.2.1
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

**Verification result:** The running configuration shows that the three additional exclusion statements are present.

## 5. ROOT CAUSE AND TECHNICAL ASSESSMENT

The DHCP server's address-conflict detection process identified router interface addresses that were not excluded from the dynamic address pools. Because those addresses were already configured on the routers, the DHCP server's probes received responses and the server logged address conflicts.

The missing exclusion statements were added, ensuring that the identified router interface addresses would not be offered to DHCP clients.
