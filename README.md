# k8s-cluster-hardening

A deliberately weak k3s cluster hardened one finding at a time — RBAC scoping, Pod Security, NetworkPolicies, CIS benchmarking and Falco — with before/after kube-bench and Kubescape scores.

**Status:** in progress. See [PLAN.md](PLAN.md).

> The manifests under `manifests/weak/` and `k3s/weak/` are insecure on purpose. Apply them only to an isolated lab.

## Lab

Three-node k3s cluster (one control plane, two workers) on Proxmox, with a Kali VM as the attacker. Cluster objects are deployed with Argo CD; k3s server settings are applied over SSH.

## Rules of engagement

1. Targets are the lab addresses in `10.10.10.0/24` and nothing else.
2. Dummy secrets only. No real credentials, keys or data enter the cluster.
3. The weak cluster stays off any network that other devices share.
4. Reset cluster objects through Git and k3s settings by restoring the previous config; reinstall k3s if that fails.

## Layout

| Path | Contents |
|---|---|
| `bootstrap/` | Argo CD install and root app |
| `apps/` | One Argo CD Application per component |
| `manifests/` | Weak and hardened manifests |
| `k3s/` | Weak and hardened server config |
| `falco/` | Custom rules |
| `scans/` | Scan reports |
| `findings/` | One write-up per finding |
| `report/` | Before and after report |
