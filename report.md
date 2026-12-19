# Lab Assignment Report - M2 MoSIG Cloud Computing

**Group:** Tatiana KHOODARUTH, Kimia KHAMELDOU  

---

## 1. Base Steps 

### Deploying the Original Application in GKE

#### Observed Behavior

When checking pod statuses after deployment, almost all pods reached the Running state, except adservice, which remained stuck in Pending:

```text
NAME                                     READY   STATUS    RESTARTS   AGE
adservice-7dd46d9b8d-fnblt               0/1     Pending   0          7m20s
cartservice-7ffdf988dc-7jhrm             1/1     Running   0          7m23s
checkoutservice-68777547f4-p6k4h         1/1     Running   0          7m24s
currencyservice-84fb88dd7b-2bqqw         1/1     Running   0          7m25s
emailservice-547c4c5974-mfzb9            1/1     Running   0          7m22s
frontend-fcc8bb9c5-ftx54                 1/1     Running   0          7m21s
loadgenerator-668d777589-kwlh4           1/1     Running   0          7m25s
paymentservice-654c7cbfc4-5lp5f          1/1     Running   0          7m22s
productcatalogservice-685f8d7cbb-pcgrl   1/1     Running   0          7m24s
recommendationservice-645fd7555d-nsnsk   1/1     Running   0          7m21s
redis-cart-788fbddc7-8t562               1/1     Running   0          7m23s
shippingservice-5454f646c8-8x5bv         1/1     Running   0          7m24s
```

This occurs because the default Standard GKE cluster does not have enough allocatable CPU across its default nodes to satisfy the sum of CPU requests of all 12 pods.

---

#### Question 1: GKE Autopilot Mode

> **Question:** *In the README file, it is suggested to start a GKE cluster configured in "Autopilot" mode (as opposed to "standard" mode). Using this mode would solve the problem we just observed. Briefly explain what is this Autopilot mode and why it hides the problem.*

**Answer:**  
Autopilot does auto scaling for the needs of our cluster. Since we don't have auto pilot activated, we see that one of the containers stays in pending state, and therefore we have to manually ask for more resources. 

Here is what google explains about auto pilot mode in GKE:

“GKE Autopilot is a mode of operation in GKE in which Google manages your infrastructure configuration, including your nodes, scaling, security, and other preconfigured settings. Autopilot mode is optimized to run most production workloads, and provisions compute resources based on your Kubernetes manifests.”
(refrence: https://docs.cloud.google.com/kubernetes-engine/docs/concepts/autopilot-overview )

---

#### Question 2: requests vs. limits

> **Question:** *Which of the two parameters (requests and limits) actually matters when Kubernetes decides that it can deploy a service on a worker node?*

**Answer:**  
Requests is the important parameter for the scheduler. Limit just puts a limit on max allocation of resources for a certain container. 

As the official Kubernetes doc explains:
“When you specify the resource request for containers in a Pod, the kube-scheduler uses this information to decide which node to place the Pod on. When you specify a resource limit for a container, the kubelet enforces those limits so that the running container is not allowed to use more of that resource than the limit you set. The kubelet also reserves at least the request amount of that system resource specifically for that container to use.” 
(ref: https://kubernetes.io/docs/concepts/configuration/manage-resources-containers/ )

```text
khademloukimia@cloudshell:~/microservices-demo/kustomize (lab2-516008)$ kubectl delete deployment loadgenerator
deployment.apps "loadgenerator" deleted from default namespace

NAME                                     READY   STATUS    RESTARTS   AGE
adservice-7dd46d9b8d-fnblt               1/1     Running   0          40m
cartservice-7ffdf988dc-7jhrm             1/1     Running   0          40m
checkoutservice-68777547f4-p6k4h         1/1     Running   0          40m
currencyservice-84fb88dd7b-2bqqw         1/1     Running   0          40m
emailservice-547c4c5974-mfzb9            1/1     Running   0          40m
frontend-fcc8bb9c5-ftx54                 1/1     Running   0          40m
paymentservice-654c7cbfc4-5lp5f          1/1     Running   0          40m
productcatalogservice-685f8d7cbb-pcgrl   1/1     Running   0          40m
recommendationservice-645fd7555d-nsnsk   1/1     Running   0          40m
redis-cart-788fbddc7-8t562               1/1     Running   0          40m
shippingservice-5454f646c8-8x5bv         1/1     Running   0          40m
```

> **Question:** *Select 2 services among those that seem less critical in the application to reduce their resource requirement and justify your choices in the report.*

**Answer:**  
We can chose ad service and recommendation service, since these two are not critical for a shopping app. In order to change cpu request, we changed the yaml file of the services in base directory. And we need to re-apply customization as explained in the github repo of the app.

```
kubectl apply -k

Output:
deployment.apps/recommendationservice configured
deployment.apps/adservice configured
```

To check if kubernetes really applied the changes, we check with:
kubectl describe deployment [adservice / recomendationservice]

Output for ad:

