# Project plan: attack and harden a k3s cluster

## Ground rules

- Targets are the lab addresses in `10.10.10.0/24` and nothing else.
- Dummy secrets only.
- The weak cluster stays off any network that other devices share.
- Every command uses `KUBECONFIG=~/.kube/k3s-lab.yaml`.
- No VM snapshots. Cluster objects are reset with Git, k3s settings by restoring the previous config, and reinstalling k3s is the last resort.
- The repo is public. Never commit kubeconfigs, the k3s token, encryption keys or the Argo CD admin password.

## Lab

| Machine | Role | Address |
|---|---|---|
| k3s-cp1 | Control plane | 10.10.10.201 |
| k3s-w1 | Worker | 10.10.10.202 |
| k3s-w2 | Worker | 10.10.10.203 |
| Kali | Attacker | 10.10.10.147 |

k3s v1.37.4, Ubuntu 24.04. Argo CD deploys cluster objects. Scripts over SSH apply k3s server config.

## Repo layout

```
bootstrap/    Argo CD install and the root app
apps/         one Argo CD Application per component
manifests/    weak/ and hardened/
k3s/          weak/ and hardened/ server config, apply script
scripts/      kubectl guard, scans, checks
falco/  scans/  findings/  report/
```

## Findings

| # | Finding | Applied by |
|---|---|---|
| 1 | Anonymous API access | k3s config, plus RBAC through Argo CD |
| 2 | Workload bound to cluster-admin | Argo CD |
| 3 | No Pod Security admission | Argo CD |
| 4 | No NetworkPolicies | Argo CD |
| 5 | Secrets as env vars, unencrypted at rest | Argo CD and k3s config |
| 6 | Root containers, no resource limits | Argo CD |
| 7 | Unverified, unscanned image | Argo CD |
| 8 | Default kubelet and API server settings | k3s config and node sysctls |
| 9 | No audit logging | k3s config |
| 10 | No runtime detection | Argo CD (Falco) |

---

## Phase 0: Preflight and repo skeleton

**Goal:** everything needed to start, with no change to the cluster.

1. Create the folders, `.gitignore` and README with the ground rules.
2. Write `scripts/k.sh`, which runs kubectl with the lab kubeconfig and stops if the context is not `k3s-lab`.
3. Get SSH working to all three nodes. Only `k8s-cp1` has an SSH alias today.
4. Confirm Kali's address and that it reaches `10.10.10.201:6443`.
5. Confirm the nodes reach GitHub and the image registries.
6. Check Proxmox host free RAM.
7. Install Kubescape on the Mac.

**Done when:** SSH works to all nodes, the guard script works and Kali reaches the API.

## Phase 1: Baseline scans

**Goal:** record the bare cluster before anything is added.

1. Run kube-bench as a Job on each node, pinned to `--benchmark k3s-cis-1.11` (the newest k3s CIS profile it ships). Note in the report that k3s 1.37 may be newer than the profile was written for.
2. Run Kubescape against the cluster with the NSA and MITRE frameworks.
3. Save JSON to `scans/baseline/` and delete the Jobs.

**Done when:** all reports are saved and pass, fail and warn totals are written down.

## Phase 2: Argo CD

**Goal:** Git drives the cluster.

1. Install a pinned Argo CD version with kustomize, on the workers, without Dex or notifications.
2. Create the root app that loads `apps/`.
3. Reach the UI with port-forward only.
4. Change the admin password and keep it out of Git.
5. Sync a test app to prove the loop, then remove it.

This phase needs the first commit and push, because Argo CD reads from GitHub.

**Done when:** a pushed change appears in the cluster without `kubectl apply`.

## Phase 3: Make it weak

**Goal:** all weak settings in place, with a working demo app.

Demo app: a web front end in `shop-web` and Redis in `shop-data`, with a dummy password. An `intruder` namespace holds a test pod.

1. App: runs as root, no requests or limits, password in an env var, old public image (choose one where Trivy reports criticals).
2. RBAC: the web service account is bound to `cluster-admin`, and `system:anonymous` can list pods in `shop-web`.
3. No Pod Security labels, NetworkPolicies or admission policies.
4. k3s config: `anonymous-auth=true`. Audit logging, encryption and CIS settings stay at their defaults.
5. Scan again into `scans/before/`, including a Trivy image scan.

**Done when:** the app works and a check script shows every weak setting is present.

## Phase 4: Reproduce each risk

**Goal:** evidence for each finding, saved in `findings/NN-name.md`.

| # | Proof |
|---|---|
| 1 | `curl` from Kali with no credentials lists pods |
| 2 | Using the web pod's token, read Secrets in another namespace |
| 3 | A privileged pod with a host mount is accepted |
| 4 | The intruder pod reaches Redis |
| 5 | The password shows in the container environment and in the SQLite datastore on cp1 |
| 6 | `id` in the container returns root, and the pod has no limits |
| 7 | Trivy lists critical CVEs, and any registry is accepted |
| 8 | Failed kube-bench checks |
| 9 | After the actions above, no record of who did them |
| 10 | A shell opened in a container raises no alert |

**Done when:** ten files each hold a command and its real output.

## Phase 5: Harden, one commit per fix

**Goal:** close findings 1 to 9. After each fix, repeat its proof and check the app still works.

| Order | # | Fix | Watch for |
|---|---|---|---|
| 1 | 9 | Audit policy, log path and rotation | Create the log directory first; watch cp1 disk and RAM |
| 2 | 1 | Remove the anonymous binding, set `anonymous-auth=false` | `curl` returns 401 |
| 3 | 2 | Namespaced Role with only what is needed | Turn off token mounting if the app needs no API access |
| 4 | 5 | Mount the Secret as a file, enable secrets encryption | Follow the k3s steps for an existing cluster; old SQLite revisions may keep plaintext for a while |
| 5 | 7 | Clean image and a registry allow-list policy | Limit the policy to the demo namespaces |
| 6 | 6 | Non-root, requests and limits, policy requiring them | Redis needs a writable data directory |
| 7 | 3 | Enforce `restricted` on the demo namespaces | Test with a bare pod, not a Deployment |
| 8 | 4 | Default deny, then allow web to Redis | Allow DNS as well |
| 9 | 8 | `protect-kernel-defaults`, admission plugins, kubelet arguments, kubeconfig mode 600 | Set sysctls on every node before restarting |

**Done when:** all nine proofs now fail.

## Phase 6: Runtime detection

**Goal:** close finding 10.

1. Deploy Falco through Argo CD using the modern eBPF driver, in a namespace allowed to run privileged.
2. Add 3 to 5 custom rules: shell in a container, Secret or service account token read, unexpected outbound connection, write to a system directory.
3. Trigger each rule on purpose and save the alerts.

**Done when:** every custom rule has fired once.

## Phase 7: Verify

1. Replay all ten proofs on the final cluster.
2. Run kube-bench, Kubescape and Trivy into `scans/after/`.
3. List remaining failures as fixed, accepted (with a reason) or not applicable. Argo CD, Falco and k3s's own Helm accounts will appear here.

**Done when:** nothing is left unexplained.

## Phase 8: Report and publish

1. Write `report/before-and-after-report.md`: executive summary, scope and method, one section per finding, scan table, detection, recommendations.
2. Finish the README with a diagram and steps to reproduce.
3. Check the whole Git history for secrets.
4. Export the report to PDF.

**Done when:** the repo reads well to someone who has never seen the lab.
