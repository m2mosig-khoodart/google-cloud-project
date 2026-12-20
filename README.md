# Google Cloud Project

This project deploys the Online Boutique application on Google Kubernetes Engine (GKE), with its monitoring and a load generator.

## 1. Before you start

Check these three things:

```bash
ansible --version
ls gke-terraform/microservices-demo/release/kubernetes-manifests.yaml
gcloud container clusters list --project [PROJECT_ID]
```

- Ansible is missing: `sudo apt update && sudo apt install -y ansible`
- The manifest file is missing: run `git clone --depth 1 https://github.com/GoogleCloudPlatform/microservices-demo.git` in `gke-terraform`
- A cluster named `shop` already exists: see "Common problems"

## 2. Deploy everything

```bash
cd gke-terraform
terraform init
terraform apply -var project_id=[PROJECT_ID]
```

Terraform creates the cluster, then runs the Ansible playbooks:

1. `kube_conf.yml` configures `kubectl`
2. `deploy_onlineshop.yml` deploys Online Boutique
3. `monit/deploy_monit.yaml` installs Prometheus, Grafana and the Redis exporter

## 3. Check the deployment

```bash
kubectl get nodes
kubectl get pods
kubectl get pods -n monitoring
```

Address of the shop:

```bash
kubectl get service frontend-external
```

## 4. Open Grafana

```bash
kubectl get service monitoring-grafana -n monitoring
kubectl get secret monitoring-grafana -n monitoring -o jsonpath='{.data.admin-password}' | base64 -d; echo
```

Open `http://EXTERNAL-IP`. The user is `admin` and the second command gives the password.

## 5. Send load

This creates a VM that runs the load generator. From the main directory:

```bash
cd loadgen-vm
terraform init
terraform apply -var project_id=[PROJECT_ID] -var frontend_ip=[SHOP_IP]
```

Check it after 2 or 3 minutes:

```bash
gcloud compute ssh loadgen --zone europe-west12-a --project [PROJECT_ID] --command "sudo docker logs --tail 30 loadgen"
```

The number of users is set by `USERS` in `start.sh`.

## 6. Delete everything

The cluster and the VM cost money while they are running.

```bash
# in loadgen-vm
terraform destroy -var project_id=[PROJECT_ID] -var frontend_ip=[SHOP_IP]

# in gke-terraform: remove the public IPs, then the cluster
kubectl delete service frontend-external
kubectl delete service monitoring-grafana -n monitoring
terraform destroy -var project_id=[PROJECT_ID]
```

## Project structure

- `gke-terraform/cluster_setup.tf`: creates the cluster and runs the playbooks.
- `gke-terraform/kube_conf.yml`: configures access to the cluster.
- `gke-terraform/deploy_onlineshop.yml`: deploys Online Boutique.
- `gke-terraform/monit/deploy_monit.yaml`: installs the monitoring.
- `gke-terraform/microservices-demo/`: Online Boutique application and Kubernetes manifests.
- `loadgen-vm/`: creates the load generator VM.
