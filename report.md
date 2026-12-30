# Lab Assignment Report - M2 MoSIG Cloud Computing

**Group:** Tatiana KHOODARUTH, Kimia KHAMELDOU  

---
## Main achievements

**Automation**
- The whole deployment is automated with Terraform and Ansible: creating the GKE cluster, connecting kubectl, deploying the shop and installing the monitoring stack run with a single `terraform apply`.
- The load generator VMs are also created automatically with Terraform. *(added)*

**Base steps**
- All base steps are done, and the questions are answered.
- Reconfiguring the application with Kustomize: the load generator is removed from the cluster, and the CPU requests of two less critical services are halved. *(added)*
- Deploying the load generator outside the cluster, on separate VMs. *(added)*

**Advanced steps**
- Monitoring: Prometheus and Grafana deployed in the cluster, with the node exporter and cAdvisor, and preconfigured dashboards for nodes and pods.
- Performance evaluation: load tests from 20 to 800 users with 4 load generator VMs, and analysis of throughput, response time and failures.
- Canary releases:
  - deploying v1 and v2 at the same time, with 25% of the traffic going to v2 (Istio), and checking the split in Kiali *(added: Kiali)*
  - switching completely to v2 automatically with Flagger

**Bonus steps**
- Monitoring: Redis exporter, and Prometheus alerts (CPU, memory, Redis), visible in Grafana.
- Performance evaluation: identifying the bottleneck (the frontend).
- Canary releases: automatic detection of a faulty version (v3 with added latency) and automatic rollback with Flagger.

### Deploying the application

From the very beginning of the project, our goal was to automate the deployment as much as possible, using Terraform and Ansible. We first tried to do everything with Terraform alone, but we ran into syntax problems that we could not solve, which led us to use Ansible as well. Fortunately, the Ansible documentation is clearer, and its syntax turned out to be easier to use and to understand.

#### Making the cluster creation and the shop deployment automatic

**Cluster creation.** The cluster is prepared by the file `cluster_setup.tf`. Its Terraform configuration is copied from the example from the Terraform documentation of the Google provider, which we modified for our needs.
(ref: https://registry.terraform.io/providers/hashicorp/google/latest/docs/resources/container_cluster) 

**Cluster credentials.** Once the cluster is created, Ansible retrieves its credentials and connects kubectl to it (see `kube_conf.yml`). 

**Deploying the shop.** The shop is deployed by the playbook `deploy_onlineshop.yml`, with Kustomize, following the Online Boutique Kustomize tutorial. (more details and explanation in base steps)

These playbooks are based on the one provided by the professors in the "cloud_mpi" tutorial.

**Resources.** During the project, we kept running into resource problems, because in addition to the application we had to install the monitoring stack, the Istio sidecars, and other components (for ex while moving between versions). To solve this, we increased the number of nodes to 4 and (in flagger step) reduced the CPU allocated to the services of the application.



## 1. Base Steps 

### Observed Behavior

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

This happens because the default Standard GKE cluster does not have enough allocatable CPU on its nodes for the sum of the CPU requests of all 12 pods. The scheduler cannot find a node with enough free CPU for adservice, so the pod waits.

---

#### Question 1: GKE Autopilot Mode

> **Question:** *In the README file, it is suggested to start a GKE cluster configured in "Autopilot" mode (as opposed to "standard" mode). Using this mode would solve the problem we just observed. Briefly explain what is this Autopilot mode and why it hides the problem.*

**Answer:**
In Standard mode, we choose the number and type of nodes ourselves, so the cluster has a fixed capacity. If the pods request more CPU than the nodes have, some pods stay Pending, like `adservice` here.

In Autopilot mode, Google manages the nodes for us. It creates and sizes the nodes according to the resources that the pods request. When a new pod does not fit, Autopilot simply adds capacity, so a pod never stays Pending because of a lack of nodes. We also pay per pod (for its requests) instead of per node.

So Autopilot hides the problem: the application still needs this amount of resources, but the cluster grows automatically, and we no longer see that our nodes are too small.

>Google describes it as follows:
>"GKE Autopilot is a mode of operation in GKE in which Google manages your infrastructure configuration, including your nodes, scaling, security, and other preconfigured settings. Autopilot mode is optimized to run most production workloads, and provisions compute resources based on your Kubernetes manifests."
>(reference: https://docs.cloud.google.com/kubernetes-engine/docs/concepts/autopilot-overview)


---

#### Question 2: requests vs. limits

> **Question:** *Which of the two parameters (requests and limits) actually matters when Kubernetes decides that it can deploy a service on a worker node?*

**Answer:**  
Requests is the important parameter for the scheduler. Limit just puts a limit on max allocation of resources for a certain container. 

As the official Kubernetes doc explains:
“When you specify the resource request for containers in a Pod, the kube-scheduler uses this information to decide which node to place the Pod on. When you specify a resource limit for a container, the kubelet enforces those limits so that the running container is not allowed to use more of that resource than the limit you set. The kubelet also reserves at least the request amount of that system resource specifically for that container to use.” 
(ref: https://kubernetes.io/docs/concepts/configuration/manage-resources-containers/ )

We first deleted the default loadgenerator deployment, because the load generator should run outside the cluster (see the next sections). This freed enough CPU for adservice:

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

We lowered their CPU requests in their YAML files in the kustomize/base directory, and applied the Kustomize configuration again, as explained in the application's repository:
```
kubectl apply -k

Output:
deployment.apps/recommendationservice configured
deployment.apps/adservice configured
```

To check if kubernetes really applied the changes, we check with:
kubectl describe deployment [adservice / recomendationservice]

Output for ad:
```text
...
    Limits:
      cpu:     300m
      memory:  300Mi
    Requests:
      cpu:      100m
      memory:   180Mi
    Liveness:   grpc <pod>:9555  delay=20s timeout=1s period=15s #success=1 #failure=3
    Readiness:  grpc <pod>:9555  delay=20s timeout=1s period=15s #success=1 #failure=3
    Environment:
      PORT:        9555
...
```

Output for recommendation:
```text
...
    Limits:
      cpu:     200m
      memory:  450Mi
    Requests:
      cpu:      50m
      memory:   220Mi
    Liveness:   grpc <pod>:8080  delay=0s timeout=1s period=5s #success=1 #failure=3
    Readiness:  grpc <pod>:8080  delay=0s timeout=1s period=5s #success=1 #failure=3
    Environment:
      PORT:                          8080
...
```

#### Analyzing the Provided Configuration (`frontend.yaml`)

Frontend service:
What it does (taken from explanation given in git repo):
“Exposes an HTTP server to serve the website. Does not require signup/login and generates session IDs for all users automatically.” 
Also based on the below schema, it communicates with 7 other services. 

![image]


The file contains 4 Kubernetes objects:
- Deployment frontend: runs the frontend pods and keeps them running
- Service frontend (ClusterIP): gives the frontend an address that is reachable **only inside** the cluster, used by other services
- Service frontend-external (LoadBalancer): gives the frontend a **public** IP address, through an external load balancer 
- ServiceAccount frontend: the identity the pods use inside the cluster

The whole frontend yaml (the comments explain what each part is): 

```khademloukimia@cloudshell:~/microservices-demo/kustomize/base (lab2-516008)$ cat frontend.yaml 


apiVersion: apps/v1
kind: Deployment /
metadata:
  name: frontend //deployment name 
  labels:
    app: frontend
spec:
  selector: 
    matchLabels:
      app: frontend
  template:
    metadata:
      labels:
        app: frontend
      annotations: // this part does health probing. 
        sidecar.istio.io/rewriteAppHTTPProbers: "true"
    spec:
      serviceAccountName: frontend // explained at the end
      securityContext: //configuration de sécurité 
        fsGroup: 1000
        runAsGroup: 1000
        runAsNonRoot: true
        runAsUser: 1000
      containers: 
        - name: server // the name of the container is server, explained at the end
          securityContext:
            allowPrivilegeEscalation: false //prevents the child to have more privilege than its parent
            capabilities:
              drop:
                - ALL
            privileged: false
            readOnlyRootFilesystem: true // read-only access to the fs , frontend should not write files
          image: us-central1-docker.pkg.dev/google-samples/microservices-demo/frontend:v0.10.4
          ports:
          - containerPort: 8080 // http localhost
          readinessProbe: // probes to check if the service is ready to receive traffic
            initialDelaySeconds: 10
            httpGet:
              path: "/_healthz"
              port: 8080
              httpHeaders:
              - name: "Cookie"
                value: "shop_session-id=x-readiness-probe"
          livenessProbe: // probes to check if the service is up
            initialDelaySeconds: 10
            httpGet:
              path: "/_healthz"
              port: 8080
              httpHeaders:
              - name: "Cookie"
                value: "shop_session-id=x-liveness-probe"
          env:
          - name: PORT
            value: "8080"
//These are the services frontend communicates with (the last one must be some service that is not implemented in our version)
          - name: PRODUCT_CATALOG_SERVICE_ADDR
            value: "productcatalogservice:3550"
          - name: CURRENCY_SERVICE_ADDR
            value: "currencyservice:7000"
          - name: CART_SERVICE_ADDR
            value: "cartservice:7070"
          - name: RECOMMENDATION_SERVICE_ADDR
            value: "recommendationservice:8080"
          - name: SHIPPING_SERVICE_ADDR
            value: "shippingservice:50051"
          - name: CHECKOUT_SERVICE_ADDR
            value: "checkoutservice:5050"
          - name: AD_SERVICE_ADDR
            value: "adservice:9555"
          - name: SHOPPING_ASSISTANT_SERVICE_ADDR // what is this one?? 
            value: "shoppingassistantservice:80"

          # # ENV_PLATFORM: One of: local, gcp, aws, azure, onprem, alibaba
          # # When not set, defaults to "local" unless running in GKE, otherwies auto-sets to gcp
          # - name: ENV_PLATFORM
          #   value: "aws"
          - name: ENABLE_PROFILER
            value: "0"
          # - name: CYMBAL_BRANDING
          #   value: "true"
          # - name: ENABLE_ASSISTANT
          #   value: "true"
          # - name: FRONTEND_MESSAGE
          #   value: "Replace this with a message you want to display on all pages."
          # As part of an optional Google Cloud demo, you can run an optional microservice called the "packaging service".
          # - name: PACKAGING_SERVICE_URL
          #   value: "" # This value would look like "http://123.123.123"

          resources: // obviously about resource allocation for the service
            requests:
              cpu: 100m
              memory: 64Mi
            limits:
              cpu: 200m
              memory: 128Mi
---
apiVersion: v1
kind: Service
metadata:
  name: frontend
  labels:
    app: frontend
spec:
  type: ClusterIP // Exposes the Service on a cluster-internal IP. Choosing this value makes the Service only reachable from within the cluster.  (taken from official k8s doc: https://kubernetes.io/docs/concepts/services-networking/service/#loadbalancer )
  selector:
    app: frontend
  ports:
  - name: http
    port: 80
    targetPort: 8080
---
apiVersion: v1
kind: Service 
metadata:
  name: frontend-external 
  labels:
    app: frontend
spec:
  type: LoadBalancer //Exposes the Service externally using an external load balancer. (taken from official k8s doc: https://kubernetes.io/docs/concepts/services-networking/service/#loadbalancer )
  selector:
    app: frontend
  ports:
  - name: http
    port: 80
    targetPort: 8080
---
apiVersion: v1 
kind: ServiceAccount //A service account is a type of non-human account that, in Kubernetes, provides a distinct identity in a Kubernetes cluster. (taken from official k8s doc: https://kubernetes.io/docs/concepts/security/service-accounts/ )
metadata:
  name: frontend
```


Using "describe pod" command, we can see information about the container of frontend service, “server”:

```text
$ kubectl describe pod frontend
...
  server:
    Container ID:   containerd://e7072c4c902ff230a1b2a6e9ee09129b0dc8e94682eaebc9f87fceeefe619170
    Image:          us-central1-docker.pkg.dev/google-samples/microservices-demo/frontend:v0.10.4
    Image ID:       us-central1-docker.pkg.dev/google-samples/microservices-demo/frontend@sha256:4ed23083391deed59d3dab4a3c72d6c49120f6100f45593b87a537dc094397cd
    Port:           8080/TCP
    Host Port:      0/TCP
    State:          Running
      Started:      Sat, 19 Dec 2026 13:41:37 +0000
    Ready:          True
    Restart Count:  0
    Limits:
      cpu:     200m
      memory:  128Mi
    Requests:
      cpu:      100m
      memory:   64Mi
    Liveness:   http-get http://:8080/_healthz delay=10s timeout=1s period=10s #success=1 #failure=3
    Readiness:  http-get http://:8080/_healthz delay=10s timeout=1s period=10s #success=1 #failure=3
    Environment:
      PORT:                             8080
      PRODUCT_CATALOG_SERVICE_ADDR:     productcatalogservice:3550
      CURRENCY_SERVICE_ADDR:            currencyservice:7000
      CART_SERVICE_ADDR:                cartservice:7070
      RECOMMENDATION_SERVICE_ADDR:      recommendationservice:8080
      SHIPPING_SERVICE_ADDR:            shippingservice:50051
      CHECKOUT_SERVICE_ADDR:            checkoutservice:5050
      AD_SERVICE_ADDR:                  adservice:9555
      SHOPPING_ASSISTANT_SERVICE_ADDR:  shoppingassistantservice:80
      ENABLE_PROFILER:                  0
...
```

- Container ID: Unique identifier of the running container.
- Image: Docker image used to create the container.
- Port: Container listens on port 8080.
- State: Running: Container is currently running.
- Ready: True: It's ready to receive traffic.
- Restart Count: 0: It hasn't restarted.
- Limits / Requests: CPU and memory resources assigned to the container.
- Liveness: Checks whether the container is still healthy.
- Readiness: Checks whether the container can receive traffic.
- Environment: Configuration values used to connect to other microservices.

References: Kubernetes Services (https://kubernetes.io/docs/concepts/services-networking/service/), Service Accounts (https://kubernetes.io/docs/concepts/security/service-accounts/).

---

### Automating Infrastructure and Load Generator Deployment in GCP 

#### Automating GKE Cluster Provisioning with Terraform 

The idea is to use Terraform for automating load generation:
We need to create a vm, then run the load generator container in it. And we want terraform to take care of the whole process for us. 

To create a VM, we use the file provided by professors. 
We should modify it in a way to run the container inside the VM and inject load. 

In order to automate load injection using terraform, we use the terraform tutorial for running containers: https://developer.hashicorp.com/terraform/tutorials/docker-get-started/infrastructure-as-code 
Docker provider documentation:
https://registry.terraform.io/providers/kreuzwerker/docker/latest/docs 

The load generator runs in VMs that are outside the GKE cluster but in the same zone, so that the network between the load generator and the shop does not limit the results.

`loadgen-vm/main.tf` creates `vm_count` VMs with a public IP. The project, the frontend IP and the number of VMs are arguments:

```bash
terraform apply -var project_id=[PROJECT_ID] -var frontend_ip=[SHOP_IP] -var vm_count=4
```

Instead of configuring the VMs by hand or with Ansible, we give each VM a startup script (`metadata_startup_script`). Terraform fills in the frontend IP with `templatefile`:

```hcl
metadata_startup_script = templatefile("start.sh", { ip = var.frontend_ip })
```

When the VM boots, `start.sh` installs Docker and runs the official load generator image from Artifact Registry, so that the image does not need to be rebuilt on each VM:

```bash
#!/bin/bash
apt-get update
apt-get install -y docker.io
docker run -d --name loadgen -e FRONTEND_ADDR=${ip} -e USERS=10 -e RATE=1 \
  us-central1-docker.pkg.dev/online-boutique-ci/microservices-demo/loadgenerator:v0.10.7
```

For the performance evaluation, `start.sh` runs Locust several times in a row with an increasing number of users and saves the results as CSV files (see Performance evaluation).

To check that a VM sends load:

```bash
gcloud compute ssh loadgen-0 --zone europe-west12-a --command "sudo docker logs --tail 30 loadgen"
```

![image](Images/IMG3-load-generator.png)

![image](Images/IMG4-load-generator.png)

---
## 2. Advanced Steps

# TO DO => A VERIFIER report struct 
### Monitoring the application and the infrastructure

Prometheus collects metrics by regularly reading them from a web page, in a specific format. Many programs do not provide their metrics in this format.

An exporter is a small program that reads the metrics of a component and translates them for Prometheus. Grafana then displays them as graphs.


cAdvisor (Container Advisor) provides container users an understanding of the resource usage and performance characteristics of their running containers. It is a running daemon that collects, aggregates, processes, and exports information about running containers.
(ref: https://github.com/google/cadvisor)

The node exporter runs on every node and gives the resource usage of the machines, such as CPU, memory and disk. cAdvisor, which is built into the Kubernetes nodes, gives the resource usage of each container, which lets us follow each pod.

These metrics show how many resources a service uses, but not what it is doing. A dedicated exporter gives more specific information. 

(for example, a Redis exporter would show the number of commands per second handled by the database that stores the shopping carts).

#### Installation and deplyment

 
**Deployment.** Since installing kubernetes apps by hand is painful, we use "helm" to take care of installations for us. We installed the monitoring with the kube-prometheus-stack Helm chart, in a `monitoring` namespace. This chart installs Prometheus, Grafana and the node exporter, and configures Prometheus to read the cAdvisor metrics. The installation is done by our Ansible playbook `monit/deploy_monit.yml`, which is launched automatically by Terraform after the shop is deployed.
(ref: https://github.com/prometheus-community/helm-charts/tree/main/charts/kube-prometheus-stack)

**Opening Grafana.** We give grafana an external IP by setting its service type to load balancer (as we have seen previously, the load balancer gives the service an external ip), so that we can have access to grafana web interface.

**Dashboards.** The chart comes with already configured Grafana dashboards, so we did not have to create them.

(ref: https://github.com/grafana-community/helm-charts)

This picture shows per pod CPU usage in Grafana:

![image](Images/pod.png)

(We forgot to take a screenshot of per node resource consumption, soorry! but it is installed with heml chart during cluster setup). 

!! see bonus part for more specific metrics and alerts !!

### Performance evaluation

#### The VMs
To evaluate the performance, we ran 4 load generator VMs at the same time, outside the GKE cluster. they simulated from 20 to 800 users, in 5 levels (20, 100, 200, 400, 800), each lasting 5 minutes with a 1 minute pause between them.

The VMs are created with Terraform (see "Load generator using VM" in the base steps). The instructions to run the test are in loadgen-vm/README.md.


#### Methodology

**Locust parameters.** The load generator image runs Locust with this command (last line of its Dockerfile):

```text
ENTRYPOINT locust --host="http://${FRONTEND_ADDR}" --headless -u "${USERS:-10}" -r "${RATE:-1}" 2>&1
```

We used this line to increase the number of customers. however we didnt change rate. 

Locust also reads its other options from environment variables prefixed with `LOCUST_` [ref: Locust configuration]. We used two of them:

- `LOCUST_RUN_TIME=5m`: each test lasts 5 minutes, then Locust stops.
- `LOCUST_CSV=/results/users_N`: Locust saves its results (number of requests, failures, response times) in CSV files, for later analysis [ref: Locust CSV].

(see start.sh file in loadgen directory)

**Several Locust instances.** One VM runs one Locust process, and our VMs are small (`e2-small`). If one VM had to simulate all the users, its CPU or network could become the bottleneck, and we would measure the limits of the VM instead of the limits of the shop. We therefore ran **4 VMs in parallel** (`vm_count=4` in Terraform), all with the same levels. The total number of users is 4 × `USERS`: **20, 100, 200, 400 and 800 users**.

**Configuration of the shop.** The shop runs with its default configuration: one pod per service, with the default CPU and memory requests and limits (for example, the frontend is limited to 0.2 CPU core).

(until this point, we didnt add any sidecars or any replicas of services)


#### Results 

**Throughput.** The graph below shows how many requests per second the shop processes at each level, compared to an ideal line where the throughput would grow proportionally to the number of users. Up to 200 users, the measured throughput follows the ideal line. After that, it moves away from it: at 400 users the shop processes 77 requests/s, and at 800 users only 99 requests/s, while the ideal line would give about 179. Doubling the users from 400 to 800 adds only 29% of throughput: the shop reaches its maximum, around 100 requests/s.

![image](Images/1_throughput.png)


**Response time.** Locust gives the response time as percentiles: the median (50th percentile) is the time of a typical request, and the 95th percentile means that 95% of the requests were faster than this value. The median stays around 20 ms up to 100 users, then increases to 95 ms at 200 users, 682 ms at 400 users and 3.3 s at 800 users. Users wait much longer, but the throughput barely increases: requests are waiting in queues, which is the sign of saturation.

![image](Images/2_response_time.png)


The high percentiles show how the slowest requests behave. From the 90th to the 95th percentile, the response time increases strongly. at 100 users it is multiplied by 2.9 (94 ms to 272 ms), and at 200 users by 1.8 (400 ms to 712 ms). This means that most requests are fast, but the slowest 5 to 10% already have to wait. The tail can be even worse. at 100 users, the response time is multiplied by 3.3 from the 95th to the 98th percentile (272 ms to 897 ms). At 400 and 800 users, the gap between the percentiles becomes smaller, because almost all requests are slow.


**Timeline.** This graph shows the median response time of one VM during the whole test. The pink areas are the periods when Locust injects load. The white gaps are the 1-minute pauses between levels, when Locust is stopped, so there is no data. At the start of each level there is a short peak, because the new users all start in the first seconds. After that, the response time becomes stable. It stays low up to 200 users, increases progressively during the 400-user level until about 680 ms, and goes up to 4 s at 800 users, where the system is clearly saturated.

![image](Images/4_timeline.png)


**Failures.** We observe no significant failures, even when the frontend is almost saturated. The shop becomes slower, but it keeps answering the requests.


!! see the bonus part for max performance and bottleneck analysis !!


### Canary releases

In this step, we implemented ceanary releases for a statelss microservice, `productcatalogservice`, which reads the product list from `products.json` and exposes a gRPC API on port `3550`. We chose `productcatalogservice` rather than `frontend` because it is stateless, requires no changes to the external `LoadBalancer`, and its updates are immediately visible on the storefront.

#### 1. Creating v2

We created v2 by modifying `src/productcatalogservice/products.json` to rename "Sunglasses" to "Watermelon Sunglasses", then built and pushed the new image (`productcatalog_v2`) to GCP Artifact Registry (`europe-west12-docker.pkg.dev/<PROJECT_ID>/shop/productcatalog_v2`).

#### 2. Co-existing v1 and v2 with a 75% / 25% Traffic Split (Istio)

##### Design and Technical Choices
Standard Kubernetes Services load-balance by pod count and at the TCP connection level, which cannot enforce an accurate 75%/25% split across persistent HTTP/2 gRPC connections between `frontend` and `productcatalogservice`. We therefore used Istio (automated in `canary/deploy_istio.yml` and `canary/deploy_canary.yml`, following the `istio-canary-gke` demo).

##### Problem Encountered (Istio Resource Constraints)
When installing Istio with its default profile, istiod and the injected istio-proxy sidecars requested too much CPU and memory for our 4 e2-medium nodes, leaving pods stuck in Pending:

```text
Events:
  Type     Reason             Age                   From                Message
  ----     ------             ----                  ----                -------
  Warning  FailedScheduling   109s (x3 over 7m6s)   default-scheduler   0/4 nodes are available: 4 Insufficient cpu, 4 Insufficient memory.
```

**Solution:** In `canary/deploy_istio.yml`, we lowered Istio's resource requests via istioctl install (pilot: 100m CPU / 512Mi RAM. global.proxy sidecars: 10m CPU / 40Mi RAM), labeled the default namespace with istio-injection=enabled, and recreated the shop pods so every pod started cleanly (2/2 Running) with an Envoy sidecar.

##### Deployment and Verification
Running `ansible-playbook canary/deploy_canary.yml` performed the following steps:
1. Labeled the stable `productcatalogservice` deployment pods with `version: v1`.
2. Applied `canary/destinationrule.yaml` to define two Istio subsets (v1 and v2).
3. Deployed `canary/productcatalog-v2.yaml` (`productcatalogservice-v2`, labeled `version: v2`).
4. Applied `canary/vs-split-traffic.yaml`, an Istio VirtualService routing **75%** of requests to subset v1 and **25%** to subset v2.

**Traffic Split Verification:**  
We verified the 75%/25% distribution using **Kiali's Versioned App Graph** (istioctl dashboard kiali), which showed traffic from frontend split ~75% to `productcatalogservice` (v1) and ~25% to `productcatalogservice-v2` (v2), and confirmed by refreshing the storefront (where "Watermelon Sunglasses" appeared roughly 1 out of every 4 refreshes).

![Kiali 75/25 traffic split](Images/kiali-v1-v2.png)

#### 3. Full Switch to v2 (Flagger)

##### Design and Technical Choices
To automate the transition from v1 to v2 without manual weight edits or service disruption, we used **Flagger** (automated in `flagger/deploy_flagger.yml` with `flagger/productcatalog-canary.yaml`), connected to Istio's Prometheus and `flagger-loadtester`.

Before applying Flagger, we removed the manual Istio canary manifests (`vs-split-traffic.yaml`, `destinationrule.yaml`, `productcatalog-v2.yaml`) because Flagger creates and manages its own VirtualService, DestinationRule, and primary deployment.

##### Rollout Configuration (`flagger/productcatalog-canary.yaml`)
- Applying the Canary resource caused Flagger to create `productcatalogservice-primary` (running v1) and scale `productcatalogservice` down to 0.
- Updating the image with `kubectl set image deployment/productcatalogservice server=europe-west12-docker.pkg.dev/<PROJECT_ID>/shop/productcatalog_v2` triggered Flagger's progressive rollout (interval: 30s, stepWeight: 5, maxWeight: 50, threshold: 10), validating two Prometheus metrics at every step under hey load:
  - `request-success-rate` >= 99%
  - `request-duration` <= 500ms

##### Result and Zero-Downtime Guarantees
After freeing CPU resources and re-triggering the rollout, Flagger successfully promoted v2:

```text
$ kubectl get canaries
NAME                    STATUS      WEIGHT   LASTTRANSITIONTIME
productcatalogservice   Succeeded   0        2026-12-27T16:13:04Z

$ kubectl get pods | grep productcatalog
productcatalogservice-primary-69f956444b-mh2zs   2/2     Running   0          2m16s

$ kubectl get deployments | grep productcatalog
productcatalogservice           0/0     0            0           3h1m
productcatalogservice-primary   1/1     1            1           59m

$ kubectl describe canary productcatalogservice | tail -n 5
  Normal   Synced  2m16s   flagger  Copying productcatalogservice.default template spec to productcatalogservice-primary.default
  Normal   Synced  106s    flagger  Routing all traffic to primary
  Normal   Synced  76s     flagger  Promotion completed! Scaling down productcatalogservice.default
```

## 3. Bonus Steps 


### Monitoring the application and the infrastructure

#### Collecting more specific metrics

The node exporter and cAdvisor show how many resources each service uses, but not what it is doing. For example, cAdvisor tells us how much CPU redis-cart uses, but not how many operations Redis processes. To get this information, we deployed the Redis exporter, which reads the metrics of redis-cart (the database storing the shopping carts) and gives them to Prometheus.
(ref: https://github.com/oliver006/redis_exporter)



We installed it with the prometheus-redis-exporter Helm chart, in the same Ansible playbook as the rest of the monitoring. We gave it the address of Redis (`redis://redis-cart.default:6379`) and enabled a ServiceMonitor with the label `release: monitoring`. Prometheus only reads the ServiceMonitors that have the label of its Helm release, so without this label, the Redis metrics would not be collected.
(ref: https://github.com/prometheus-community/helm-charts/tree/main/charts/prometheus-redis-exporter)

[Screenshot: rate(redis_commands_processed_total[5m]) during a load test]

![image](Images/redis_query.png)


#### Raising alerts

In deploy_monit file we install the charts with our added alerts file. 

Alerts are basicly prometheus quesries. by making an alert we are actually telling prometheus to do this specific query and give us an "alert" whenever the query returns true. When the condition becomes true, the alert is first pending. If it stays true for 1 minute (for: 1m), it becomes firing.
(the queries are copied from other people on stack overflow, add ref.)

We also tried to send the alerts by email, but we did not manage to make it work. The alerts are still raised, and their state can be seen in Grafana.

Here is an example of our highMem alert (it becomes firing when memory use is more than 40%)

![image](Images/mem_at_fifty.png)
![image](Images/mem_firing.png)



### Performance evaluation


**Maximum performance.** Following the definition of the maximum performance, we look at when adding clients stops increasing the throughput. From 200 to 400 users, the throughput is multiplied by 1.8, but the median response time is multiplied by 7 (95 ms → 682 ms). From 400 to 800 users, the throughput only increases by 29% (77 → 99 requests/s), while the median response time reaches 3.3 s. The maximum performance of the default deployment is therefore around 80–100 requests/s, reached between 200 and 400 users.
(see the graph in performance evaluation part).


**Bottleneck.**
#### Bottleneck

Our first idea was to look at how much CPU each service uses while the load is injected. In Grafana, we divided the CPU used by each pod by its CPU limit (the maximum CPU Kubernetes allows it to use). A value of 1 means that the pod uses all the CPU it is allowed to use: Kubernetes does not give it more, so new requests have to wait.

![image](Images/bottle.png)

The graph shows that the frontend is the first service to reach its limit: it is at about 0.93 during the 4th level and almost 1 during the 5th level. Other services also get close to their limit at the last level, like recommendationservice (about 0.95), but later than the frontend.

However, a service using a lot of CPU is not necessarily the one making the application slow. Maybe the frontend still manages to answer, and another service makes it wait. The best way to check this would be to look at traces, but we did not have time to do it. Instead, we used the Locust CSV files, which give the response time of each page separately.

each page of the shop calls different services, but all pages go through the frontend. If one backend service was the problem, only the pages that use it would be slow. But at 400 users, all pages are slow in the same way, with a median of about 650 ms: product pages (~650 ms), the cart (698 ms), the checkout (587 ms), and even /setCurrency (708 ms). So the waiting happens in the frontend, the only part shared by all pages.
(bro this took TIME i am hating perf analysis 0-0)


Both observations lead to the same conclusion: the frontend is the bottleneck. With its default CPU limit, it cannot handle more than about 100 requests per second, so the whole application cannot go faster.

A possible solution is to increase the number of replicas of the frontend (for example with `kubectl scale deployment frontend --replicas=2`). The frontend does not store any data (the cart is stored in Redis), so several copies can run at the same time, and the Kubernetes Service shares the requests between them. However, the gain would be limited: other services, like recommendationservice, were also close to their CPU limit and would become the next bottleneck. More replicas also need more CPU on the nodes, so the cluster might need more resources. but again we didnt have time to do this part either, this project is taking so much time bro.




### Canary releases

To test automated canary validation and rollback, we built a defective version v3 (`productcatalog_v3`) of `productcatalogservice` by injecting a 3-second artificial latency into each request (exceeding the 500ms request-duration limit configured in `flagger/productcatalog-canary.yaml`).

#### Experiment and Results
We deployed v3 using:

```sh
kubectl set image deployment/productcatalogservice \
  server=europe-west12-docker.pkg.dev/cloud-comp-lab/shop/productcatalog_v3
```

Watching the Canary status (`kubectl get canaries -w`):

```text
NAME                    STATUS        WEIGHT   LASTTRANSITIONTIME
productcatalogservice   Progressing   0        2026-12-27T16:16:34Z
productcatalogservice   Progressing   5        2026-12-27T16:17:04Z
productcatalogservice   Progressing   5        2026-12-27T16:17:34Z
...
productcatalogservice   Progressing   5        2026-12-27T16:22:04Z
productcatalogservice   Failed        0        2026-12-27T16:22:34Z
```

And checking the deployments afterward:

```text
$ kubectl get deployment
NAME                            READY   UP-TO-DATE   AVAILABLE   AGE
...
productcatalogservice           0/0     0            0           3h17m
productcatalogservice-primary   1/1     1            1           75m
...
```

#### Conclusion
Flagger routed 5% of traffic to v3, detected that request-duration violated the 500ms threshold across 10 consecutive 30-second checks (~5 minutes), halted traffic progression at 5%, marked the release as Failed, shifted 100% of traffic back to `productcatalogservice-primary`, and scaled v3 down to 0/0. As a result, `productcatalogservice-primary` remained safely on `v2` without degrading the live application.

### Review of recent publications 


# THIS IS CANARY DRAFT 
```Before deploying v3 we increased the latency of product-catalog service and after trying to deploy it we can observe in canary that after processing it for around 5 min it then fails. Meaning then the primary product-catalog used for deployment remains v2.

tatianagaspard10@cloudshell:~/google-cloud-project/gke-terraform (cloud-comp-lab)$ kubectl set image deployment/productcatalogservice server=europe-west12-docker.pkg.dev/cloud-comp-lab/shop/productcatalog_v3
deployment.apps/productcatalogservice image updated


tatianagaspard10@cloudshell:~/google-cloud-project/gke-terraform (cloud-comp-lab)$ kubectl get canaries -w
NAME                    STATUS        WEIGHT   LASTTRANSITIONTIME
productcatalogservice   Progressing   0        2026-12-27T16:16:34Z
productcatalogservice   Progressing   5        2026-12-27T16:17:04Z
productcatalogservice   Progressing   5        2026-12-27T16:17:34Z
productcatalogservice   Progressing   5        2026-12-27T16:18:04Z
productcatalogservice   Progressing   5        2026-12-27T16:18:34Z
productcatalogservice   Progressing   5        2026-12-27T16:19:04Z
productcatalogservice   Progressing   5        2026-12-27T16:19:34Z
productcatalogservice   Progressing   5        2026-12-27T16:20:04Z
productcatalogservice   Progressing   5        2026-12-27T16:20:34Z
productcatalogservice   Progressing   5        2026-12-27T16:21:04Z
productcatalogservice   Progressing   5        2026-12-27T16:21:34Z
productcatalogservice   Progressing   5        2026-12-27T16:22:04Z
productcatalogservice   Failed        0        2026-12-27T16:22:34Z



tatianagaspard10@cloudshell:~/google-cloud-project/gke-terraform (cloud-comp-lab)$ kubectl get deployment 
NAME                            READY   UP-TO-DATE   AVAILABLE   AGE
adservice                       1/1     1            1           3h17m
cartservice                     1/1     1            1           3h17m
checkoutservice                 1/1     1            1           3h17m
currencyservice                 1/1     1            1           3h17m
emailservice                    1/1     1            1           3h17m
flagger-loadtester              1/1     1            1           86m
frontend                        1/1     1            1           3h17m
paymentservice                  1/1     1            1           3h17m
productcatalogservice           0/0     0            0           3h17m 
productcatalogservice-primary   1/1     1            1           75m => primary deployment service is v2
recommendationservice           1/1     1            1           3h17m
redis-cart                      1/1     1            1           3h17m
shippingservice                 1/1     1            1           3h17m
tatianagaspard10@cloudshell:~/google-cloud-project/gke-terraform (cloud-comp-lab)$ 
```


