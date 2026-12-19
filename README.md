# Google Cloud Project

This project deploys the Online Boutique application on Google Kubernetes Engine (GKE).

## 1. Create the GKE cluster with Terraform

Terraform is used to create the GKE cluster and its infrastructure.

From the `gke-terraform` directory, run:

```bash
terraform init
terraform plan
terraform apply -var project_id=[PROJECT_ID]
```

## 2. Configure kubectl

After the cluster has been created, run the Ansible playbook to retrieve the cluster credentials and configure `kubectl`:

```bash
ansible-playbook kube_conf.yml -e project_id=[PROJECT_ID]
```

Check that the cluster is accessible:

```bash
kubectl get nodes
```

## 3. Deploy Online Boutique

The Online Boutique Kubernetes manifests are located in the `microservices-demo` directory.

Run the deployment playbook:

```bash
ansible-playbook deploy_onlineshop.yml
```

Check the deployed pods:

```bash
kubectl get pods
```

## Project structure

- `cluster_setup.tf`: Terraform configuration for creating the GKE cluster.
- `kube_conf.yml`: Ansible playbook for configuring access to the cluster.
- `deploy_onlineshop.yml`: Ansible playbook for deploying Online Boutique.
- `microservices-demo/`: Online Boutique application and Kubernetes manifests.

