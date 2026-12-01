#!/usr/bin/env bash
# Usage: sudo ./vmlab/lab-up.sh

set -euo pipefail

if (( EUID != 0 )); then
    echo "Usage: sudo $0" >&2
    exit 1
fi

SCRIPTDIR=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
# shellcheck disable=SC1091
source "${SCRIPTDIR}"/common.sh

VM_BRIDGE="opelabu-br"
HOST_BRIDGE="opelabh-br"
LIBVIRT_WORKDIR=/var/lib/libvirt/images/openpe-lab

print_step "Tearing down libvirt components"
LIBVIRT_WORKDIR="${LIBVIRT_WORKDIR}" "${SCRIPTDIR}/vms/vms-down.sh"

print_step "Tearing down podman components"
VM_BRIDGE="${VM_BRIDGE}" HOST_BRIDGE="${HOST_BRIDGE}" "${SCRIPTDIR}/frr/frr-down.sh"

print_step "Removing DNS"
dnsline="192.168.110.10 api.sno-lab.example.com"
sed -i "/${dnsline}/d" /etc/hosts

echo 'OpenPERouter lab removed.'
