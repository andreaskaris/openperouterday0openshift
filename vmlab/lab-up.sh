#!/usr/bin/env bash
# Usage: sudo ./vmlab/lab-up.sh /path/to/appliance.iso /path/to/agentconfig.noarch.iso

set -euo pipefail

SCRIPTDIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck disable=SC1091
source "${SCRIPTDIR}"/common.sh

print_step "Verifying input parameters"
if (( EUID != 0 )) || (( $# != 2 )); then
  print_usage
  exit 1
fi
APPLIANCE_IMAGE="$(realpath "${1}")"
CONFIG_IMAGE="$(realpath "${2}")"
if ! [[ -f "${APPLIANCE_IMAGE}" && -f "${CONFIG_IMAGE}" ]]; then
  print_usage
  exit 1
fi

print_step "Defining constants"
LIBVIRT_WORKDIR="/var/lib/libvirt/images/openpe-lab"
VM_BRIDGE="opelabu-br"
HOST_BRIDGE="opelabh-br"

print_step "Defining configurable variables"
MIN_DISK="100"
MASTER_MEMORY="${MASTER_MEMORY:-16384}"
MASTER_DISK="${MASTER_DISK:-${MIN_DISK}}"
MASTER_VCPU="${MASTER_VCPU:-8}"
WORKER_MEMORY="${WORKER_MEMORY:-8192}"
WORKER_DISK="${WORKER_DISK:-${MIN_DISK}}"
WORKER_VCPU="${WORKER_VCPU:-4}"

for value in \
  "${MASTER_MEMORY}" \
  "${MASTER_DISK}" \
  "${MASTER_VCPU}" \
  "${WORKER_MEMORY}" \
  "${WORKER_DISK}" \
  "${WORKER_VCPU}"; do
    [[ "${value}" =~ ^[1-9][0-9]*$ ]] || { echo 'VM sizing must be positive integers' >&2; exit 1; }
done
(( MASTER_DISK >= MIN_DISK )) || { echo "MASTER_DISK must be at least ${MIN_DISK}" >&2; exit 1; }
(( WORKER_DISK >= MIN_DISK )) || { echo "WORKER_DISK must be at least ${MIN_DISK}" >&2; exit 1; }

print_step "Verifying dependencies (binaries)"
for command in podman sudo nft dnsmasq chronyd virsh qemu-img ip sysctl envsubst; do
    command -v "${command}" >/dev/null || { echo "Missing command: ${command}" >&2; exit 1; }
done
[[ -e /dev/kvm ]] || { echo 'KVM is required' >&2; exit 1; }

print_step "Verifying dependencies (podman and libvirt)"
VIRSH=(virsh -c qemu:///system)
"${VIRSH[@]}" list --all >/dev/null || { echo 'Cannot connect to system libvirt' >&2; exit 1; }
podman info >/dev/null || { echo 'Cannot connect to Podman' >&2; exit 1; }

print_step "Checking that libvirt resources were properly cleaned up from previous run"
for network in openpe-underlay openpe-management; do
    if "${VIRSH[@]}" net-info "${network}" >/dev/null 2>&1; then
        echo "libvirt network already exists: ${network}" >&2
        exit 1
    fi
done
for name in "${NAMES[@]}"; do
    if "${VIRSH[@]}" dominfo "openpe-${name}" >/dev/null 2>&1; then
        echo "libvirt domain already exists: openpe-${name}" >&2
        exit 1
    fi
done

print_step "Checking that podman resources were properly cleaned up from previous run"
for name in "${VM_BRIDGE}" "${HOST_BRIDGE}"; do
    if podman network inspect "${name}" >/dev/null 2>&1; then
        echo "podman network already exists: ${name}"
        exit 1
    fi
done
if podman pod inspect external >/dev/null 2>&1; then
    echo "podman pod already exists: external"
    exit 1
fi
if podman inspect host-frr >/dev/null 2>&1; then
    echo "podman container already exists: host-frr"
    exit 1
fi

print_step "Making sure that working directory is gone"
[[ ! -e "${LIBVIRT_WORKDIR}" ]] || { echo 'Lab files already exist; run lab-down.sh first' >&2; exit 1; }

print_step "Creating working directory"
mkdir -p "${LIBVIRT_WORKDIR}"

print_step "Copying images to working directory"
cp "${APPLIANCE_IMAGE}" "${LIBVIRT_WORKDIR}"
cp "${CONFIG_IMAGE}" "${LIBVIRT_WORKDIR}"

print_step "Setting up infrastructure with the following interfaces"
print_interfaces

print_step "Creating external FRR"
"${SCRIPTDIR}/frr/frr-up.sh"

print_step "Configuring VMs"
MASTER_MEMORY="${MASTER_MEMORY}" MASTER_DISK="${MASTER_DISK}" MASTER_VCPU="${MASTER_VCPU}" \
  WORKER_MEMORY="${WORKER_MEMORY}" WORKER_DISK="${WORKER_DISK}" WORKER_VCPU="${WORKER_VCPU}" \
    "${SCRIPTDIR}/vms/vms-up.sh"

print_step "Configuring DNS"
# TBD: In theory, the following should work instead of a static entry in /etc/hosts.
# However, NetworkManager is very finicky:
# cat <<EOF > /etc/NetworkManager/conf.d/lab-dns-servers.conf
# [global-dns-domain-*]
# servers=10.100.0.1
# EOF
# systemctl restart NetworkManager
dnsline="192.168.110.10 api.sno-lab.example.com"
if ! grep -q "${dnsline}" /etc/hosts; then
  echo "${dnsline}" >> /etc/hosts
fi
