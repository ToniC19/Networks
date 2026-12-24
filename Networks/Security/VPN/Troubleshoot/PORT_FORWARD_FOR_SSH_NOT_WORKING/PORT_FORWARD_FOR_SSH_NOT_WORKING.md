# SSH PORT FORWARDING TO THE MIKROTIK ROUTER NOT WORKING

## SUMMARY

1. SSH client was unable to access the Mikrotik router, even though both Virtual IP address and Policy were already set for port forwarding
2. The policy was inspected with ```show firewall policy``` and another problem was found. The ```srcaddr``` was set to ```all```
3. The Virtual IP configuration was inspected and a misconfigured ```extip``` was found. The field assigns the destination address of the SSH server but the SSH client's address was set instead
4. The solution was deleting the misconfigured entry in the Virtual IP address configuration and handling the ```srcaddr``` misconfiguration by mapping it to a pool of addresses object of the permitted SSH clients, which needed to be created with ```config firewall address```.

## 1. PROBLEM DESCRIPTION
The port forwarding rule configured on the FortiGate to provide SSH access to our MikroTik router from the LAN was not working for the client with source address 192.168.15.6.
![alt text](image-1.png)
![alt text](image.png)

## 2. TROUBLESHOOTING METHODOLOGY
### 2.1. INSPECT THE POLICIES IN THE FORTIGATE
#### FORTIGATE
```FortiOS
FGT-VM64-KVM-4TSHTX # show firewall policy
  edit 2
        set name "Allow_SSH"
        set uuid 4f2bb210-fe12-51f1-b0c2-ef8d37bfb86b
        set srcintf "port1"
        set dstintf "port2"
        set action accept
        set srcaddr "all"
        set dstaddr "SSH_Mikrotik"
        set schedule "always"
        set service "SSH"
        set logtraffic disable
    next
end
```
With `srcaddr` set to `all`, any client should be able to reach the `SSH_Mikrotik` object over SSH, but the connection still failed.

In addition, `srcaddr` should be restricted later, because the policy currently allows any device coming in through the FortiGate's WAN interface to attempt SSH access.

The Virtual IP object was then inspected to check its configuration.

```FortiOS
FGT-VM64-KVM-4TSHTX # show firewall vip
config firewall vip
    edit "SSH_Mikrotik"
        set uuid 6aad92e4-fe3d-51f1-3834-9291c65d45f2
        set extip "192.168.15.6"
        set mappedip "172.16.128.49"
        set extintf "port1"
        set portforward enable
        set extport 2222
        set mappedport 22
    next
end
```
**Problem found:** the `extip` field is misconfigured. It contains the SSH client's address, but this field defines the destination address that the SSH client connects to.

## 3. SOLUTION
The solution was to remove the incorrect value from the Virtual IP object and to adjust the policy so that it allows only the appropriate clients instead of all sources.

#### FORTIGATE
```FortiOS
FGT-VM64-KVM-4TSHTX # config firewall vip

FGT-VM64-KVM-4TSHTX (vip) # edit SSH_Mikrotik

FGT-VM64-KVM-4TSHTX (SSH_Mikrotik) # unset extip

FGT-VM64-KVM-4TSHTX (SSH_Mikrotik) # next

FGT-VM64-KVM-4TSHTX (vip) # end
```
To restrict the policy, an address object covering the permitted hosts was created and set as the policy's source address.

```FortiOS
FGT-VM64-KVM-4TSHTX # config firewall address

FGT-VM64-KVM-4TSHTX (address) # edit "Hosts_LAN"
new entry 'Hosts_LAN' added

FGT-VM64-KVM-4TSHTX (Hosts_LAN) # set associated-interface port1

FGT-VM64-KVM-4TSHTX (Hosts_LAN) # set type iprange

FGT-VM64-KVM-4TSHTX (Hosts_LAN) # set start-ip 192.168.15.1

FGT-VM64-KVM-4TSHTX (Hosts_LAN) # set end-ip 192.168.15.200

GT-VM64-KVM-4TSHTX (Hosts_LAN) # next

FGT-VM64-KVM-4TSHTX (address) # end

FGT-VM64-KVM-4TSHTX # config firewall policy

FGT-VM64-KVM-4TSHTX (policy) # edit 2

FGT-VM64-KVM-4TSHTX (2) # set srcaddr Hosts_LAN

FGT-VM64-KVM-4TSHTX (2) # next

FGT-VM64-KVM-4TSHTX (policy) # end
```

## 4. VERIFICATION
After these changes, the SSH client was able to access the MikroTik router successfully.
![alt text](image-2.png)
![alt text](image-3.png)

## 5. ROOT CAUSE AND TECHNICAL ASSESSMENT

The root cause was an incorrect `extip` value in the `SSH_Mikrotik` Virtual IP. It was set to the SSH client's address (192.168.15.6) instead of the destination address the client connects to. As a result, incoming SSH connections did not match the Virtual IP, no destination translation to 172.16.128.49 took place, and the traffic never reached the MikroTik router.

The policy's `srcaddr all` setting did not cause the failure. However, it was broader than necessary, so it was replaced with the `Hosts_LAN` address object to limit which clients can attempt SSH access.