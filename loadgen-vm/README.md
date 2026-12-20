to see if the internal loadgenerator is not running (to make sure):
kubectl get deployment loadgenerator


kubectl get service frontend-external => get external IP

To deploy the load generator VM targeting the GKE `frontend-external` IP:

```sh
terraform init
terraform apply -var project_id=<PROJECT_ID> -var frontend_ip=<FRONTEND_EXTERNAL_IP>
```

To free GCP resources immediately after testing:

```sh
terraform destroy -var project_id=<PROJECT_ID> -var frontend_ip=<FRONTEND_EXTERNAL_IP>
```
