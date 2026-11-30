#!/bin/bash

print_step() {
  echo "============================================="
  echo "${1}"
  echo "============================================="
}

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

print_interfaces() {
  echo "  VM interface:"
  echo "    Bridge: ${VM_BRIDGE}"

  echo "  Host interface:"
  echo "    Bridge: ${HOST_BRIDGE}"
}
