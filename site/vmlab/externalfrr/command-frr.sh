#!/bin/bash

set -euo pipefail

VM_IFACE="${VM_IFACE}"
HOST_IFACE="${HOST_IFACE}"
ISIS_NET="${ISIS_NET}"

LOOPBACK="lo"
FRR_CONF_DIR="/etc/frr/"

echo "Assigning loopback IP..."
ip addr add "${ROUTER_ID}/32" dev "${LOOPBACK}" 2>/dev/null || true

echo "Setting SRv6 sysctls..."
sysctl -w net.ipv4.ip_forward=1 >/dev/null
sysctl -w net.ipv6.conf.all.forwarding=1 >/dev/null
sysctl -w net.ipv6.seg6_flowlabel=1 >/dev/null 2>&1 || true
sysctl -w net.ipv6.conf.all.seg6_enabled=1 >/dev/null 2>&1 || true
sysctl -w net.ipv6.conf.default.seg6_enabled=1 >/dev/null 2>&1 || true
sysctl -w "net.ipv6.conf.${VM_IFACE}.seg6_enabled=1" >/dev/null 2>&1 || true
sysctl -w net.ipv6.conf.lo.seg6_enabled=1 >/dev/null 2>&1 || true
sysctl -w net.ipv4.conf.all.rp_filter=0 >/dev/null 2>&1 || true
sysctl -w net.ipv4.conf.default.rp_filter=0 >/dev/null 2>&1 || true

echo "Creating FRR configuration..."
mkdir -p "${FRR_CONF_DIR}"
cat > "${FRR_CONF_DIR}/frr.conf" <<EOF
log file /etc/frr/frr.log debug

debug zebra events
!
interface ${VM_IFACE}
 ipv6 router isis PE
exit
!
interface ${LOOPBACK}
 ipv6 router isis PE
 isis passive
exit
!
router isis PE
 is-type level-1
 net ${ISIS_NET}
 lsp-gen-interval 2
 log-adjacency-changes
 log-pdu-drops
 segment-routing srv6
  locator MAIN
 exit
exit
!
segment-routing
 srv6
  encapsulation
   source-address ${SRV6_SOURCE}
  exit
  locators
   locator MAIN
    prefix ${SRV6_PREFIX} block-len 32 node-len 16 func-bits 16
    behavior usid
   exit
  exit
 exit
exit
!
end
EOF

cat > "${FRR_CONF_DIR}/daemons" <<EOF
zebra=yes
bgpd=yes
isisd=yes
staticd=yes
bfdd=yes
ospfd=no
ospf6d=no
ripd=no
ripngd=no
pimd=no
ldpd=no
nhrpd=no
eigrpd=no
babeld=no
sharpd=no
pbrd=no
fabricd=no
vrrpd=no
pathd=no
EOF

cat > "${FRR_CONF_DIR}/vtysh.conf" <<EOF
service integrated-vtysh-config
EOF

echo "FRR config written to ${FRR_CONF_DIR}/"

echo "Running FRR"
/usr/lib/frr/docker-start
