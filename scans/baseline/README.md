# Baseline: bare k3s cluster

k3s v1.37.4+k3s1, three nodes, no workloads added. Scanned 1 January 2027.

## kube-bench v0.17.0, benchmark `k3s-cis-1.11`

| Node | Pass | Fail | Warn | Info |
|---|---|---|---|---|
| k3s-cp1 | 59 | 3 | 49 | 14 |
| k3s-w1 | 16 | 1 | 3 | 5 |
| k3s-w2 | 16 | 1 | 3 | 5 |
| **Total** | **91** | **5** | **55** | **24** |

Failures:

| Check | Nodes | Assessment |
|---|---|---|
| 1.2.26 `--etcd-cafile` | cp1 | Not applicable: this cluster uses SQLite, not etcd |
| 1.2.30 `--service-account-extend-token-expiration` | cp1 | Real default, to fix under finding 8 |
| 4.2.4 `--read-only-port` | all | Looks like a false failure: the kubelet runs with `--read-only-port=0` |

The benchmark may predate this k3s release.

## Kubescape 4.0.23

| Framework | Compliance |
|---|---|
| NSA | 59.2% |
| MITRE | 69.8% |
| Combined | 69.4% |

16 controls passed, 19 failed, 5 skipped. Kubelet controls C-0069 and C-0070 were not evaluated, because they need the Kubescape operator.

## Reproducing

`scans/kube-bench.yaml` is the Job template. Run `master,controlplane,node,policies` on the control plane and `node` on each worker.
The Job mounts the node filesystem read-only and should be deleted after the run.
