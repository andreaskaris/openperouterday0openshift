#!/usr/bin/env bash
# Usage: sudo ./site/vmlab/lab-up.sh /path/to/appliance.iso /path/to/agentconfig.noarch.iso
# The ISO pair must be built from srv6fullconfig with its current agent-config.yaml.
#
set -euo pipefail

SCRIPTDIR=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
source "${SCRIPTDIR}"/common.sh

print_step "Verifying input parameters"
if (( EUID != 0 )) || (( $# != 2 )); then
    echo "Usage: sudo $0 <appliance.iso> <config-image.iso>" >&2
    exit 1
fi
APPLIANCE_IMAGE=$(realpath "${1}")
CONFIG_IMAGE=$(realpath "${2}")
[[ -f "${APPLIANCE_IMAGE}" && -f "${CONFIG_IMAGE}" ]] || { echo 'Both ISO files must exist' >&2; exit 1; }

print_step "Defining variables"
VM_IFACE="${VM_IFACE:-opelabu}"
VM_IFACE_BRIDGE="${VM_IFACE}-br"
VM_IFACE_VM="${VM_IFACE}-vm"
VM_IFACE_CONTAINER="${VM_IFACE}-ctr"
VM_IPV4="${VM_IPV4:-192.168.111.1/24}"
VM_IPV6="${VM_IPV6:-fd2e:6f44:5dd8:c956::1/120}"
HOST_IFACE="${HOST_IFACE:-opelabh}"
HOST_IFACE_HOST="${HOST_IFACE}-host"
HOST_IFACE_BRIDGE="${HOST_IFACE}-br"
HOST_IFACE_CONTAINER="${HOST_IFACE}-ctr"

underlay_macs=(
    00:fb:7c:be:b9:43
    00:fb:7c:be:b9:46
    00:fb:7c:be:b9:49
    00:fb:7c:be:b9:4c
    00:fb:7c:be:b9:4f
)
idle_macs=(
    00:fb:7c:be:b9:44
    00:fb:7c:be:b9:47
    00:fb:7c:be:b9:4a
    00:fb:7c:be:b9:4d
    00:fb:7c:be:b9:50
)
management_macs=(
    00:fb:7c:be:b9:45
    00:fb:7c:be:b9:48
    00:fb:7c:be:b9:4b
    00:fb:7c:be:b9:4e
    00:fb:7c:be:b9:51
)

MIN_DISK=100
MASTER_MEMORY=${MASTER_MEMORY:-16384}
MASTER_DISK=${MASTER_DISK:-${MIN_DISK}}
MASTER_VCPU=${MASTER_VCPU:-8}
WORKER_MEMORY=${WORKER_MEMORY:-8192}
WORKER_DISK=${WORKER_DISK:-${MIN_DISK}}
WORKER_VCPU=${WORKER_VCPU:-4}

for value in \
  "${MASTER_MEMORY}" \
  "${MASTER_DISK}" \
  "${MASTER_VCPU}" \
  "${WORKER_MEMORY}" \
  "${WORKER_DISK}" \
  "${WORKER_VCPU}"; do
    [[ $value =~ ^[1-9][0-9]*$ ]] || { echo 'VM sizing must be positive integers' >&2; exit 1; }
done
(( MASTER_DISK >= MIN_DISK )) || { echo "MASTER_DISK must be at least ${MIN_DISK}" >&2; exit 1; }
(( WORKER_DISK >= MIN_DISK )) || { echo "WORKER_DISK must be at least ${MIN_DISK}" >&2; exit 1; }

print_step "Verifying dependencies (binaries)"
for command in podman sudo nft dnsmasq chronyd virsh qemu-img ip sysctl envsubst; do
    command -v "$command" >/dev/null || { echo "Missing command: $command" >&2; exit 1; }
done
[[ -e /dev/kvm ]] || { echo 'KVM is required' >&2; exit 1; }

print_step "Verifying dependencies (podman and libvirt)"
VIRSH=(virsh -c qemu:///system)
"${VIRSH[@]}" list --all >/dev/null || { echo 'Cannot connect to system libvirt' >&2; exit 1; }
podman info >/dev/null || { echo 'Cannot connect to Podman' >&2; exit 1; }

print_step "Checking that resources were properly cleaned up from previous run"
for link in "${VM_IFACE_VM}" opelabm opelabtor red lo-und lored lo-extra; do
    if ip link show "$link" >/dev/null 2>&1; then
        echo "Network link already exists: $link" >&2
        exit 1
    fi
done
for network in openpe-underlay openpe-management; do
    if "${VIRSH[@]}" net-info "$network" >/dev/null 2>&1; then
        echo "libvirt network already exists: $network" >&2
        exit 1
    fi
done
for name in "${names[@]}"; do
    if "${VIRSH[@]}" dominfo "openpe-$name" >/dev/null 2>&1; then
        echo "libvirt domain already exists: openpe-$name" >&2
        exit 1
    fi
done

print_step "Creating working directory"
export WORKDIR=/var/lib/libvirt/images/openpe-lab
[[ ! -e $WORKDIR ]] || { echo 'Lab files already exist; run lab-down.sh first' >&2; exit 1; }
mkdir -p "${WORKDIR}"

print_step "Copying images to working directory"
cp "${APPLIANCE_IMAGE}" "${WORKDIR}"
cp "${CONFIG_IMAGE}" "${WORKDIR}"

print_step "Creating external FRR"
# vm_veth_up "${VM_IFACE_BRIDGE}" "${VM_IFACE_VM}" "${VM_IFACE_CONTAINER}" "${VM_IPV4}" "${VM_IPV6}"
# veth_up "${HOST_IFACE}" "${HOST_IFACE_CONTAINER}"
VM_NETWORK="${VM_IFACE_BRIDGE}" HOST_NETWORK="${HOST_IFACE_BRIDGE}" "${SCRIPTDIR}/externalfrr/frr-up.sh"

print_step "Configuring VMs"
names=(master-0 master-1 master-2 worker-0 worker-1)
print_vm_details
echo ""
print_vm_interface
echo "    IPv4 address: ${VM_IPV4}"
echo "    IPv6 address: ${VM_IPV6}"
echo ""
print_host_interface

export VM_IFACE_BRIDGE
envsubst < "${SCRIPTDIR}/xml/underlay-net.xml" > "${WORKDIR}/underlay.xml"
envsubst < "${SCRIPTDIR}/xml/management-net.xml" > "${WORKDIR}/management.xml"
for network in underlay management; do
    "${VIRSH[@]}" net-define "${WORKDIR}/$network.xml"
    "${VIRSH[@]}" net-start "openpe-$network"
done

# PCI buses 1/2/3 give the guests enp1s0/enp2s0/enp3s0.
# enp2s0 MACs match srv6fullconfig/configimage/agent-config.yaml.
for i in "${!names[@]}"; do
    name=${names[$i]}
    export VM_NAME="openpe-$name"
    export NODE_NAME="$name"
    export IDLE_MAC="${idle_macs[$i]}"
    export UNDERLAY_MAC="${underlay_macs[$i]}"
    export MANAGEMENT_MAC="${management_macs[$i]}"
    export VM_MEMORY_MIB="${MASTER_MEMORY}"
    export VM_VCPUS="${MASTER_VCPU}"
    export VM_DISK="${MASTER_DISK}"
    if [[ "${name}" =~ "worker-" ]]; then
      export VM_MEMORY_MIB="${WORKER_MEMORY}"
      export VM_VCPUS="${WORKER_VCPU}"
      export VM_DISK="${WORKER_DISK}"
    fi
    export VM_DISK_IMAGE="${WORKDIR}/$name.qcow2"

    qemu-img create -f qcow2 "${VM_DISK_IMAGE}" "${VM_DISK}G"
    
    envsubst < "${SCRIPTDIR}/xml/pf-emulation-net.xml" > "${WORKDIR}/$name-pf.xml"
    "${VIRSH[@]}" net-define "${WORKDIR}/$name-pf.xml"
    "${VIRSH[@]}" net-start "pf-$name"
    
    envsubst < "${SCRIPTDIR}/xml/domain.xml" > "${WORKDIR}/$name.xml"
    "${VIRSH[@]}" define "${WORKDIR}/$name.xml"
    "${VIRSH[@]}" start "openpe-$name"

    ip link set "pf-$name" type bridge vlan_filtering 1
done

echo 'OpenPERouter lab started. Use virsh console, podman logs externalfrr, and the generated kubeconfig for manual checks.'
