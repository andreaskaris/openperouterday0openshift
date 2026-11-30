#!/bin/bash

set -euo pipefail

ip address add dev lo "${LOOPBACK_IP}"
