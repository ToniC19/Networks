# VPN TUNNEL BETWEEN HEADQUARTERS AND BRANCH 10 DOWN

## SUMMARY

1. The IPsec VPN tunnel between Headquarters and Branch 10 was down.
2. The gateway settings and pre-shared key showed no errors.
3. Address objects were correct, and the firewall policies referenced them and were enabled.
4. The VPN zone on both FortiGates had no member interface.
5. The IPsec tunnel interface was added to the VPN zone on both devices.
6. The tunnel came up and hosts on both LANs could reach each other.

## 1. PROBLEM DESCRIPTION
The VPN tunnel between Headquarters and Branch 10 was down.

#### FORTIGATE_BRANCH10
![alt text](image-4.png)

#### FORTIGATE_HEADQUARTER
![alt text](image-5.png)


## 2. TROUBLESHOOTING METHODOLOGY
### 2.1. INSPECTION OF TUNNEL CONFIGURATION
The tunnel configuration on each device was inspected to check the gateway addresses and the pre-shared key.

#### FORTIGATE_HEADQUARTER
![alt text](image-11.png)
#### FORTIGATE_BRANCH10
![alt text](image-10.png)

The Headquarters FortiGate is configured as a dial-up server, so no static remote gateway is defined for the branch. The branch initiates the connection to Headquarters.
The IPsec phase 1 pre-shared key matched on both FortiGates.

### 2.2. INSPECTION OF TUNNEL OBJECTS
The tunnel objects were reviewed on both devices.

#### FORTIGATE_HEADQUARTER
![alt text](image-6.png)

#### FORTIGATE_BRANCH10
![alt text](image-7.png)

### 2.3. INSPECTION OF ADDRESS OBJECTS
#### FORTIGATE_HEADQUARTER
![alt text](image-8.png)

#### FORTIGATE_BRANCH10
![alt text](image-9.png)

The address objects were correctly configured.

### 2.4. INSPECTION OF FIREWALL POLICIES
Since the address objects were correct, a misconfigured firewall policy was suspected.

#### FORTIGATE_HEADQUARTER
![alt text](image-12.png)

#### FORTIGATE_BRANCH10
![alt text](image-13.png)

The policies were enabled and referenced the correct address objects. Attention then turned to the VPN zones used by the policies.

### 2.5. INSPECTION OF VPN ZONES
#### FORTIGATE_HEADQUARTER
![alt text](image-15.png)
#### FORTIGATE_BRANCH10
![alt text](image-14.png)

**Problem found:** The VPN zone on both devices had no member interface.

## 3. SOLUTION
The IPsec tunnel interface was added as a member of the VPN zone on both devices.

#### FORTIGATE_HEADQUARTER
![alt text](image-16.png)

#### FORTIGATE_BRANCH10
![alt text](image-17.png)

## 4. VERIFICATION
The VPN tunnel came up on both devices.

#### FORTIGATE_HEADQUARTER
![alt text](image-18.png)

#### FORTIGATE_BRANCH10
![alt text](image-19.png)

End hosts on both LANs could ping each other.

#### Linux_desktop (172.16.128.50/28)
![alt text](image-20.png)

#### VPC2 (192.168.0.2/28)
```
VPC> ping 172.16.128.50

84 bytes from 172.16.128.50 icmp_seq=1 ttl=61 time=10.347 ms
84 bytes from 172.16.128.50 icmp_seq=2 ttl=61 time=6.143 ms
84 bytes from 172.16.128.50 icmp_seq=3 ttl=61 time=4.679 ms
84 bytes from 172.16.128.50 icmp_seq=4 ttl=61 time=6.551 ms
84 bytes from 172.16.128.50 icmp_seq=5 ttl=61 time=4.682 ms

```
## 5. ROOT CAUSE AND TECHNICAL ASSESSMENT

The VPN zone referenced by the firewall policies had no member interface on either FortiGate. As a result, the policies did not apply to the IPsec tunnel interface. FortiOS generally does not negotiate a route-based tunnel unless a firewall policy references its interface, directly or through a zone, so the tunnel stayed down even though the key and address objects were correct. Adding the tunnel interface to the zone linked the policies to the tunnel and restored connectivity.

**Recommendation:** When deploying a VPN, confirm that each zone contains the expected interface before testing.