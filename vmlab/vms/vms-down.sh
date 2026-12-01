#!/bin/bash

set -eu -o pipefail

LIBVIRT_WORKDIR="${LIBVIRT_WORKDIR:-/var/lib/libvirt/images/openpe-lab}"

VIRSH=(virsh -c qemu:///system)
NAMES=(master-0 master-1 master-2 worker-0 worker-1)

for i in "${!NAMES[@]}"; do
    name="${NAMES[${i}]}"
    domain="openpe-${name}"
    if "${VIRSH[@]}" dominfo "${domain}" >/dev/null 2>&1; then
        "${VIRSH[@]}" destroy "${domain}" || true
        "${VIRSH[@]}" undefine "${domain}" || true
    fi
    pf_domain="pf-${name}"
    if "${VIRSH[@]}" net-info "${pf_domain}" >/dev/null 2>&1; then
        "${VIRSH[@]}" net-destroy "${pf_domain}" || true
        "${VIRSH[@]}" net-undefine "${pf_domain}" || true
    fi
done
for network in openpe-underlay openpe-management; do
    "${VIRSH[@]}" net-destroy "${network}" || true
    "${VIRSH[@]}" net-undefine "${network}" || true
done
rm -rf "${LIBVIRT_WORKDIR}"
