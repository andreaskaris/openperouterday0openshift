#!/bin/bash

print_usage() {
  echo "Usage: sudo ${0} <appliance.iso> <config-image.iso>" >&2
}

print_step() {
  echo "============================================="
  echo "${1}"
  echo "============================================="
}

print_success() {
  local bold_green
  local color_off
  if [[ -t 1 && -z "${NO_COLOR:-}" ]]; then
    bold_green='\033[1;32m'
    color_off='\033[0m'
  fi
  echo -e "${bold_green}${1}${color_off}"
}

print_fatal() {
  local bold_red
  local color_off
  if [[ -t 2 && -z "${NO_COLOR:-}" ]]; then
    bold_red='\033[1;31m'
    color_off='\033[0m'
  fi
  echo -e "${0##*/}: ${bold_red}${1}${color_off}" >&2
  exit 1
}

print_interfaces() {
  echo "  VM interface:"
  echo "    Bridge: ${VM_BRIDGE}"

  echo "  Host interface:"
  echo "    Bridge: ${HOST_BRIDGE}"
}
