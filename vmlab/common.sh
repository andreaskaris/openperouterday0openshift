#!/bin/bash

print_usage() {
  echo "Usage: sudo ${0} <appliance.iso> <config-image.iso>" >&2
}

print_step() {
  echo "============================================="
  echo "${1}"
  echo "============================================="
}

print_interfaces() {
  echo "  VM interface:"
  echo "    Bridge: ${VM_BRIDGE}"

  echo "  Host interface:"
  echo "    Bridge: ${HOST_BRIDGE}"
}
