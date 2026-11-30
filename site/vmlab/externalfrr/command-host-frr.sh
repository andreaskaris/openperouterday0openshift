#!/bin/bash

set -euo pipefail
set -x

CONTAINER_BRIDGE="${CONTAINER_BRIDGE}"
CONTAINER_BRIDGE_IP="${CONTAINER_BRIDGE_IP}"

LOOPBACK="lo"
FRR_CONF_DIR="/etc/frr/"

echo "Assigning IP address ${CONTAINER_BRIDGE_IP} to interface ${CONTAINER_BRIDGE}"
ip address add dev "${CONTAINER_BRIDGE}" "${CONTAINER_BRIDGE_IP}"

echo "Creating FRR configuration..."
mkdir -p "${FRR_CONF_DIR}"
cat > "${FRR_CONF_DIR}/frr.conf" <<EOF
log file /etc/frr/frr.log debug

debug zebra events
!
end
EOF

cat > "${FRR_CONF_DIR}/daemons" <<EOF
zebra=yes
bgpd=no
isisd=yes
staticd=yes
bfdd=no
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
