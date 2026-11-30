#!/usr/bin/env bash
set -euo pipefail
set -x

SCRIPTDIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

# --- Configuration ---
VM_NETWORK="${VM_NETWORK}"
VM_MAPPING="to-vm"
HOST_NETWORK="${HOST_NETWORK}"
HOST_NETWORK_IP="${HOST_NETWORK_IP:-192.168.123.1/24}"
HOST_MAPPING="to-host"

# Addressing — fixed IPs for external FRR remotepe
# LOOPBACK_V6="${LOOPBACK_V6:-fc00:0:20::1}"
# UNDERLAY_V6="${UNDERLAY_V6:-fc00:100::20}"
# VRF_LO_V4="${VRF_LO_V4:-10.10.20.1/32}"
# VRF_LO_V6="${VRF_LO_V6:-fc00:10:20::1/128}"

PODNAME="${POD_NAME:-external}"
INIT_CONTAINER_NAME="${PODNAME}-init"
FRR_CONTAINER_NAME="${PODNAME}-frr"
FRR_IMAGE="${FRR_IMAGE:-quay.io/frrouting/frr:10.7.1}"
DNSMASQ_CONTAINER_NAME="${PODNAME}-dnsmasq"
DNSMASQ_IMAGE="${DNSMASQ_IMAGE:-docker.io/dockurr/dnsmasq:2.93}"
CHRONY_CONTAINER_NAME="${PODNAME}-chrony"
CHRONY_IMAGE="${CHRONY_IMAGE:-docker.io/dockurr/chrony:4}"

LOOPBACK_IP="${LOOPBACK_IP:-10.100.0.1}"
ISIS_NET="${ISIS_NET:-49.0001.0000.0000.0020.00}"
SRV6_SOURCE="${SRV6_SOURCE:-fd00:20::1}"
SRV6_PREFIX="${SRV6_PREFIX:-fd00:20::/48}"

API_VIP="${API_VIP:-192.168.110.10}"
INGRESS_VIP="${INGRESS_VIP:-192.168.110.11}"
CLUSTER_NAME="${CLUSTER_NAME:-sno-lab}"
BASE_DOMAIN="${BASE_DOMAIN:-example.com}"
CLUSTER_DOMAIN="${CLUSTER_NAME}.${BASE_DOMAIN}"

FRR_HOST_CONTAINER_NAME="host-frr"

podman network create \
  --disable-dns \
  --driver bridge \
  --ipam-driver none \
  --interface-name "${VM_NETWORK}" \
   "${VM_NETWORK}"

podman network create \
  --disable-dns \
  --driver bridge \
  --ipam-driver none \
  --interface-name "${HOST_NETWORK}" \
   "${HOST_NETWORK}"

podman pod create \
  --name "${PODNAME}" \
  --network podman:interface_name=eth0 \
  --network "${HOST_NETWORK}:interface_name=${HOST_MAPPING}" \
  --network "${VM_NETWORK}:interface_name=${VM_MAPPING}"

podman create \
  --pod "${PODNAME}" \
  --privileged \
  --name "${INIT_CONTAINER_NAME}" \
  -v "${SCRIPTDIR}/command-init.sh:/command.sh" \
  --env "LOOPBACK_IP=${LOOPBACK_IP}" \
  "${FRR_IMAGE}" \
  /command.sh

podman create \
  --pod "${PODNAME}" \
  --privileged \
  --name "${FRR_CONTAINER_NAME}" \
  -v "${SCRIPTDIR}/command-frr.sh:/command.sh" \
  --env "ROUTER_ID=${LOOPBACK_IP}" \
  --env "VM_IFACE=${VM_MAPPING}" \
  --env "HOST_IFACE=${HOST_MAPPING}" \
  --env "ISIS_NET=${ISIS_NET}" \
  --env "SRV6_SOURCE=${SRV6_SOURCE}" \
  --env "SRV6_PREFIX=${SRV6_PREFIX}" \
  --entrypoint '["/sbin/tini", "--"]' \
  "${FRR_IMAGE}" \
  /command.sh

podman create \
  --pod "${PODNAME}" \
  --privileged \
  --name "${DNSMASQ_CONTAINER_NAME}" \
  -v "${SCRIPTDIR}/command-dnsmasq.sh:/command.sh" \
  --env "LOOPBACK_IP=${LOOPBACK_IP}" \
  --env "API_VIP=${API_VIP}" \
  --env "INGRESS_VIP=${INGRESS_VIP}" \
  --env "CLUSTER_DOMAIN=${CLUSTER_DOMAIN}" \
  --entrypoint '["/sbin/tini", "--"]' \
  "${DNSMASQ_IMAGE}" \
  /command.sh

podman create \
  --pod "${PODNAME}" \
  --privileged \
  --name "${CHRONY_CONTAINER_NAME}" \
  "${CHRONY_IMAGE}"

podman pod start "${PODNAME}"

podman create \
  --privileged \
  --network host \
  --name "${FRR_HOST_CONTAINER_NAME}" \
  -v "${SCRIPTDIR}/command-host-frr.sh:/command.sh" \
  --env "CONTAINER_BRIDGE=${HOST_NETWORK}" \
  --env "CONTAINER_BRIDGE_IP=${HOST_NETWORK_IP}" \
  --entrypoint '["/sbin/tini", "--"]' \
  "${FRR_IMAGE}" \
  /command.sh

podman start "${FRR_HOST_CONTAINER_NAME}"

echo "NTP server running at ${LOOPBACK_IP}"
echo "DNS server running at ${LOOPBACK_IP}"
echo ""
echo "FRR is running. Useful commands:"
echo "  podman exec -it ${FRR_CONTAINER_NAME} vtysh -c 'show isis neighbor'"
echo "  podman exec -it ${FRR_CONTAINER_NAME} vtysh -c 'show bgp summary'"
echo "  podman exec -it ${FRR_CONTAINER_NAME} vtysh -c 'show bgp ipv4 vpn'"
echo "  podman exec -it ${FRR_CONTAINER_NAME} vtysh -c 'show segment-routing srv6 locator'"
echo "  podman exec -it ${FRR_CONTAINER_NAME} vtysh"
echo ""
echo "L3VPN test (from VRF — ping master-0 br0):"
echo "  ping 192.168.110.2"
echo "  ping ${API_VIP}"
echo ""
