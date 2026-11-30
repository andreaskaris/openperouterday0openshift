#!/bin/bash

print_vm_details() {
  echo "  Masters:"
  echo "    mem: ${MASTER_MEMORY}"
  echo "    disk: ${MASTER_DISK}G"
  echo "    vcpu: ${MASTER_VCPU}"
  echo ""
  echo "  Workers:"
  echo "    mem: ${WORKER_MEMORY}"
  echo "    disk: ${WORKER_DISK}G"
  echo "    vcpu: ${WORKER_VCPU}"
}

print_vm_interface() {
  echo "  VM interface:"
  echo "    Bridge: ${VM_IFACE_BRIDGE}"
  echo "    VM side: ${VM_IFACE_VM}"
  echo "    Container side: ${VM_IFACE_CONTAINER}"
}

vm_veth_up() {
  local bridge
  local iface_bridge
  local iface_peer
  local ipv4
  local ipv6

  bridge="${1}"
  iface_bridge="${2}"
  iface_peer="${3}"
  ipv4="${4}"
  ipv6="${5}"

  ip link add "${bridge}" type bridge
  ip link set dev "${bridge}" type bridge stp_state 0
  ip address add dev "${bridge}" "${ipv4}"
  ip address add dev "${bridge}" "${ipv6}"
  ip link set dev "${bridge}" up

  ip link add "${iface_bridge}" type veth peer "${iface_peer}"
  ip link set dev "${iface_bridge}" master "${bridge}"
  ip link set dev "${iface_bridge}" up
  ip link set dev "${iface_peer}" up
}

vm_veth_down() {
  local bridge
  local iface_bridge
  local iface_peer

  bridge="${1}"
  iface_bridge="${2}"
  iface_peer="${3}"

  ip link del "${bridge}" || true
  ip link del "${iface_bridge}" || true
  ip link del "${iface_peer}"  || true
}
