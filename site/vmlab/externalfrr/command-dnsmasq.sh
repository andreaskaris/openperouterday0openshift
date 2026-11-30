#!/bin/bash

set -euo pipefail

API_VIP="${API_VIP}"
INGRESS_VIP="${INGRESS_VIP}"

DNS_CONF="/etc/dnsmasq.conf"

cat <<DNSEOF > "${DNS_CONF}"
address=/api.${CLUSTER_DOMAIN}/${API_VIP}
address=/api-int.${CLUSTER_DOMAIN}/${API_VIP}
address=/.apps.${CLUSTER_DOMAIN}/${INGRESS_VIP}
DNSEOF

echo "  DNS config: api.${CLUSTER_DOMAIN} -> ${API_VIP}"
echo "  DNS config: *.apps.${CLUSTER_DOMAIN} -> ${INGRESS_VIP}"

dnsmasq -d \
  --conf-file="${DNS_CONF}" \
  --no-dhcp-interface="lo" \
  --listen-address="${LOOPBACK_IP}" \
  --bind-interfaces \
  --no-resolv \
  --no-hosts
