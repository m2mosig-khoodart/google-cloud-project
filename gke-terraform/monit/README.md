To install monitoring tools manuellement depuis gke-terraform:
ansible-playbook monit/deploy_monit.yaml


```mermaid
flowchart LR
  VM["Loadgen VM"] -->|requests| Shop
  subgraph GKE["GKE cluster"]
    Shop["Online Boutique pods"]
    NE["node exporter"] -->|node metrics| P["Prometheus"]
    CA["cAdvisor"] -->|pod metrics| P
    Shop -.->|measured by| CA
    P --> G["Grafana"]
  end
  G --> U["Us"]
```

to get the ip adr:
kubectl get svc monitoring-grafana -n monitoring
