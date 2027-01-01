#!/usr/bin/env bash
# Usage: k3s/apply.sh weak|hardened
# Installs that state's k3s drop-in on the control plane and restarts k3s.
set -euo pipefail
state="${1:?usage: $0 weak|hardened}"
src="$(cd "$(dirname "$0")" && pwd)/$state/50-lab.yaml"
host="${K3S_HOST:-k8s-cp1}"
[[ -f "$src" ]] || { echo "no config at $src" >&2; exit 1; }

ssh "$host" 'sudo mkdir -p /etc/rancher/k3s/config.yaml.d &&
  sudo tee /etc/rancher/k3s/config.yaml.d/50-lab.yaml >/dev/null &&
  sudo systemctl restart k3s &&
  for i in $(seq 1 60); do sudo k3s kubectl get --raw /readyz >/dev/null 2>&1 && break; sleep 2; done
  sudo k3s kubectl get --raw /readyz; echo
  sudo journalctl -u k3s --since "3 min ago" | grep "Running kube-apiserver" | tail -1 | grep -o -- "--anonymous-auth=[a-z]*"' < "$src"
