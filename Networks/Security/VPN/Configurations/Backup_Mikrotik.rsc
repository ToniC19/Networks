# 2026-12-24 23:15:31 by RouterOS 7.24.7
# system id = hiV3RDCfvoC
#
/interface ethernet
set [ find default-name=ether1 ] disable-running-check=no
set [ find default-name=ether2 ] disable-running-check=no
set [ find default-name=ether3 ] disable-running-check=no
set [ find default-name=ether4 ] disable-running-check=no
/ip address
add address=172.16.128.49/28 interface=ether2 network=172.16.128.48
add address=172.16.128.66/30 interface=ether1 network=172.16.128.64
add address=172.16.128.74/30 interface=ether3 network=172.16.128.72
/ip dhcp-client
add interface=ether1 name=client1
/ip dhcp-relay
add dhcp-server=172.16.128.65 disabled=no interface=ether2 local-address=\
    172.16.128.49 name=Fortigate
/ip route
add disabled=no dst-address=0.0.0.0/0 gateway=172.16.128.65
