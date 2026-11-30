#!/bin/bash

set -euo pipefail

PODNAME="${POD_NAME:-external}"
FRR_CONTAINER_NAME="${PODNAME}-frr"
DNSMASQ_CONTAINER_NAME="${PODNAME}-dnsmasq"
CHRONY_CONTAINER_NAME="${PODNAME}-chrony"
FRR_HOST_CONTAINER_NAME="host-frr"

podman pod stop "${PODNAME}" || true
podman pod rm "${PODNAME}" || true

for iface in "${HOST_NETWORK}" "${VM_NETWORK}"; do
  podman network rm "${iface}" || true
done

podman stop "${FRR_HOST_CONTAINER_NAME}" || true
podman rm "${FRR_HOST_CONTAINER_NAME}" || true
