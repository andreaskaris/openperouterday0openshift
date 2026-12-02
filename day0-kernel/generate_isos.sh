#!/bin/bash

set -euo pipefail

SCRIPTDIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

print_usage() {
    echo "Usage: ${0} <WORKDIR> <PULL_SECRET_FILE>"
}

print_step() {
  echo "#############################################"
  echo "${1}"
  echo "#############################################"
}

print_step "Checking parameters"
WORKDIR="${1:-}"
PULL_SECRET_FILE="${2:-}"
if [[ -z "${WORKDIR}" ]]; then
    echo "ERROR: <WORKDIR> not provided"
    print_usage
    exit 1
fi
if [[ -e "${WORKDIR}" ]] && ! [[ -d "${WORKDIR}" ]]; then
    echo "ERROR: WORKDIR ${WORKDIR} must be non-existing or a directory"
    print_usage
    exit 1
fi
if [[ -z "${PULL_SECRET_FILE}" || ! -f "${PULL_SECRET_FILE}" ]]; then
    echo "ERROR: Pull secret file not found: ${PULL_SECRET_FILE:-<not provided>}"
    print_usage
    exit 1
fi

# Propagate SSH_PUB_KEY to the child scripts only when it is set to a
# non-empty value. Exporting it unconditionally (SSH_PUB_KEY="${SSH_PUB_KEY:-}")
# would make the [[ -v SSH_PUB_KEY ]] check in generate_machineconfigs.sh pass
# even when no key was provided, producing MachineConfigs with an empty
# sshAuthorizedKeys entry.
if [[ -n "${SSH_PUB_KEY:-}" ]]; then
    export SSH_PUB_KEY
fi

print_step "Running script generate_appliance.sh"
"${SCRIPTDIR}/appliance/generate_appliance.sh" "${WORKDIR}" "${PULL_SECRET_FILE}"
print_step "Running script generate_config_image.sh"
"${SCRIPTDIR}/configimage/generate_config_image.sh" "${WORKDIR}" "${PULL_SECRET_FILE}"
