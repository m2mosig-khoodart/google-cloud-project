# Monitoring

This folder installs Prometheus, Grafana and a Redis exporter in the cluster, with Helm.

```mermaid
flowchart LR
  VM["Loadgen VM"] -->|requests| Shop
  subgraph GKE["GKE cluster"]
    Shop["Online Boutique pods"] --> R["redis-cart"]
    NE["node exporter"] -->|node metrics| P["Prometheus"]
    CA["cAdvisor"] -->|pod metrics| P
    RE["Redis exporter"] -->|Redis metrics| P
    Shop -.->|measured by| CA
    R -.->|measured by| RE
    P --> G["Grafana"]
  end
  G --> U["Us"]
```

## Install

`terraform apply` already installs the monitoring. To install or update it by hand, run this from `gke-terraform`:

```bash
ansible-playbook monit/deploy_monit.yml
```

Check that all the pods in monitoring namespace are `Running`:

```bash
kubectl get pods -n monitoring
```

## Open Grafana

Get the address `EXTERNAL-IP` column (in the yml file we already set the type to loadbalancer so we dont need to patch the yaml file anymore to get external ip):

```bash
kubectl get service monitoring-grafana -n monitoring
```

Get the password:

```bash
kubectl get secret monitoring-grafana -n monitoring -o jsonpath='{.data.admin-password}' | base64 -d; echo
```

Open `http://EXTERNAL-IP` and log in with the user `admin`.
(ref: grafana doc, add link here)

## What to look at

In **Dashboards**:

- Pods: `Kubernetes / Compute Resources / Namespace (Pods)`, namespace `default`
- Nodes: `Node Exporter / Nodes`
