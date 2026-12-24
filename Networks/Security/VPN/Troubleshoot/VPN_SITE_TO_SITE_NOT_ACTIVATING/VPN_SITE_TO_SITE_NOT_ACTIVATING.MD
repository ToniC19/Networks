# VPN TUNNEL BETWEEN THE HEADQUARTERS AND BRANCH 10 DOWN

## SUMMARY

1. 
2. 
3. 
4. 
5. 
6. 

## 1. PROBLEM DESCRIPTION
The VPN tunnel between the headquarter and branch 10 was down.

#### FORTIGATE_BRANCH10
![alt text](image-4.png)

#### FORTIGATE_HEADQUARTER
![alt text](image-5.png)


## 2. TROUBLESHOOTING METHODOLOGY
### 2.1. INSPECTION ON TUNNEL CONFIGURATION
The configuration on each tunnel was inspect to check addresses and the pre-shared key

#### FORTIGATE_HEADQUARTER
![alt text](image-11.png)
#### FORTIGATE_BRANCH10
![alt text](image-10.png)

The Headquarter's fortigate is set to dial-up, so there's no static address configured.
The pre-shared key for IPsec phase 1 was correct on both fortigates

### 2.2. INSPECTION ON TUNNEL OBJECTS
#### FORTIGATE_HEADQUARTER
![alt text](image-6.png)

#### FORTIGATE_BRANCH10
![alt text](image-7.png)

### 2.3. INSPECTION ON ADDRESS OBJECTS
#### FORTIGATE_HEADQUARTER
![alt text](image-8.png)

#### FORTIGATE_BRANCH10
![alt text](image-9.png)
Addresses were correct set up

### 2.4. INSPECTION ON FIREWALL POLICIES
Since all addresses objects were correctly configured, a misconfigured policy was suspected

#### FORTIGATE_HEADQUARTER
![alt text](image-12.png)

#### FORTIGATE_BRANCH10
![alt text](image-13.png)

Policies were pointing to the right address objects and were all enabled. A misconfiguration in the VPN zones was suspected.

### 2.5. INSPECTION ON VPN ZONES
### FORTIGATE_HEADQUARTER
![alt text](image-15.png)
#### FORTIGATE_BRANCH10
![alt text](image-14.png)

**Problem found**: The  zone on both devices wasn't mapping to any interface.

## 3. SOLUTION
The solution was to set the correct configuration on both VPN zone interfaces

#### FORTIGATE_HEADQUARTER
![alt text](image-16.png)

#### FORTIGATE_BRANCH10
![alt text](image-17.png)

## 4. VERIFICATION
VPN tunnel was brought up on both devices

#### FORTIGATE_HEADQUARTER
![alt text](image-18.png)

#### FORTIGATE_BRANCH10
![alt text](image-19.png)

And end hosts on each LAN were able to ping each other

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

T
