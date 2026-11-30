#!/usr/bin/env bash
set -euo pipefail

if (( EUID != 0 )); then
    echo "Usage: sudo $0" >&2
    exit 1
fi

SCRIPTDIR=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
source "${SCRIPTDIR}"/common.sh

VM_IFACE="${VM_IFACE:-opelabu}"
VM_IFACE_BRIDGE="${VM_IFACE}-br"
VM_IFACE_CONTAINER="${VM_IFACE}-ctr"
VM_IFACE_VM="${VM_IFACE}-vm"

HOST_IFACE="${HOST_IFACE:-opelabh}"
HOST_IFACE_BRIDGE="${HOST_IFACE}-br"
HOST_IFACE_CONTAINER="${HOST_IFACE}-ctr"
HOST_IFACE_HOST="${HOST_IFACE}-host"

echo "============================================="
echo "Tearing down infrastructure with the following characteristics:"
echo "============================================="
print_vm_interface
echo ""
print_host_interface

VIRSH=(virsh -c qemu:///system)
WORKDIR=/var/lib/libvirt/images/openpe-lab
for name in master-0 master-1 master-2 worker-0 worker-1; do
    domain="openpe-$name"
    if "${VIRSH[@]}" dominfo "${domain}" >/dev/null 2>&1; then
        "${VIRSH[@]}" destroy "${domain}" || true
        "${VIRSH[@]}" undefine "${domain}" || true
    fi
    pf_domain="pf-$name"
    if "${VIRSH[@]}" net-info "${pf_domain}" >/dev/null 2>&1; then
        "${VIRSH[@]}" net-destroy "${pf_domain}" || true
        "${VIRSH[@]}" net-undefine "${pf_domain}" || true
    fi
done

for network in openpe-underlay openpe-management; do
    "${VIRSH[@]}" net-destroy "${network}" || true
    "${VIRSH[@]}" net-undefine "${network}" || true
done

VM_NETWORK="${VM_IFACE_BRIDGE}" HOST_NETWORK="${HOST_IFACE_BRIDGE}" "${SCRIPTDIR}/externalfrr/frr-down.sh"
# vm_veth_down "${VM_IFACE_BRIDGE}" "${VM_IFACE_VM}" "${VM_IFACE_CONTAINER}"
# veth_down "${HOST_IFACE}" "${HOST_IFACE_CONTAINER}"
rm -rf "${WORKDIR}"

echo 'OpenPERouter lab removed.'
