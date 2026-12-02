Preparation:
==============================

> Note: We run everything as `root`. Additional steps are needed if you are using a local user.

i. Install CentOS 9 (or RHEL 9) on your server. CentOS 10 / RHEL 10 are not compatible with dev-scripts. Select
`Virtualization Host` under `Software Selection` during the installation process. Register the system during or after
installation. The partition holding `/opt` will need a lot of disk space (minimum for the dev-scripts is 80 GB, plus
additional space for the appliance image, etc.), so aim for 500 GB to 1 TB. Update the system after installation.

```
yum update -y
reboot
```

ii. Save the secret obtained from https://cloud.redhat.com/openshift/install/pull-secret to `/opt/pull_secret.json`.

iii. Install tools and prerequisites:

```
yum install -y butane coreos-installer tmux podman pip jq libvirt
pip install yq
```

> Note: The `yq` from `pip` (the Python wrapper around `jq`) is required by the image build scripts.

Deploy:
==============================

Start a `tmux`. Inside the `tmux` session, run the following steps.

Build the appliance ISO and the config image ISO:

```
SSH_PUB_KEY="$(cat ~/.ssh/id_rsa.pub)" day0-kernel/generate_isos.sh /tmp/workdir /opt/pull_secret.json
```

> Note: All build artifacts are generated inside the work directory (`/tmp/workdir` in this example). `SSH_PUB_KEY` is
> optional; omit it if you do not want an SSH key injected into the nodes.

> Note: See `Full cleanup` for cleanup instructions.

Deploy the virtual environment:

```
./vmlab/lab-up.sh /tmp/workdir/appliance/appliance.iso /tmp/workdir/configimage/agentconfig.noarch.iso
```

> Note: VM sizing can be adjusted via the `MASTER_MEMORY`, `MASTER_DISK`, `MASTER_VCPU`, `WORKER_MEMORY`,
> `WORKER_DISK` and `WORKER_VCPU` environment variables (defaults: 16384 MB / 100 GB / 8 vCPU for the masters,
> 8192 MB / 100 GB / 4 vCPU for the workers; disks must be at least 100 GB).

Monitoring / verification:
==============================

The installer is configured to use the VRF for bootstrap-complete and install-complete, so you should be able to follow the install
status without issues.

Verify the OpenShift cluster status with:

```
export KUBECONFIG=/tmp/workdir/configimage/auth/kubeconfig
oc get nodes
oc get clusterversion
oc get co
```

You can verify the overlay status from the `FRR` pod:

```
for cmd in "show isis neighbor" "show bgp summary" "show bgp ipv4 vpn" "show segment-routing srv6 locator"; do podman exec -it external-frr vtysh -c "$cmd"; done
``` 

And on the nodes themselves:

```
ssh core@192.168.150.20 # for master-0
sudo -i
for cmd in "show isis neighbor" "show bgp summary" "show bgp ipv4 vpn" "show segment-routing srv6 locator"; do podman exec -it frr vtysh -c "$cmd"; done
```

Full cleanup:
==============================

To do a full cleanup (contrary to a partial cleanup that still leaves the registry and virtual machines, etc.), run:

```
./vmlab/lab-down.sh
```

In order to clean the appliance image for a full rebuild (e.g. if you change images and need the change
to be reflected in the mirror):

```
rm -rf /tmp/workdir/appliance/cache
```
