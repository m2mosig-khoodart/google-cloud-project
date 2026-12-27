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
Also based on the schema, it communicates with 7 other services. 

The whole frontend yaml : 


khademloukimia@cloudshell:~/microservices-demo/kustomize/base (lab2-516008)$ cat frontend.yaml 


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
          - name: SHOPPING_ASSISTANT_SERVICE_ADDR //bro what is this one?? 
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

What we have:
- Deployment
- Pod config
- Containers
- Health checks
- Services 

Using describe pod command, we can see information about the container of frontend service, “server”:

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

Container ID: Unique identifier of the running container.
Image: Docker image used to create the container.
Port: Container listens on port 8080.
State: Running: Container is currently running.
Ready: True: It's ready to receive traffic.
Restart Count: 0: It hasn't restarted.
Limits / Requests: CPU and memory resources assigned to the container.
Liveness: Checks whether the container is still healthy.
Readiness: Checks whether the container can receive traffic.
Environment: Configuration values used to connect to other microservices.

---

### Automating Infrastructure and Load Generator Deployment in GCP 

#### Automating GKE Cluster Provisioning with Terraform 

The idea to use Terraform for automating load generation:
We need to create a vm, then run the load generator container in it. And we want terraform to take care of the whole process for us. 

To create a VM, we use the file provided by professors. 
We should modify it in a way to run the container inside the VM and inject load. 

In order to automate load injection using terraform, we use the terraform tutorial for running containers: https://developer.hashicorp.com/terraform/tutorials/docker-get-started/infrastructure-as-code 
Docker provider documentation:
https://registry.terraform.io/providers/kreuzwerker/docker/latest/docs 

To run load tests outside the GKE cluster (without consuming cluster CPU/memory), we automated the deployment of a dedicated GCE virtual machine using Terraform (External node injecting load). 

// A VERIFIER 
Design and Technical Choices 
- Provisioning (main.tf): Terraform provisions a Debian 12 e2-small GCE VM (loadgen) connected to the default VPC network with a public IP (access_config), parameterized by project_id and frontend_ip.
- Configuration (start.sh): Instead of configuring the VM manually, we pass a metadata_startup_script that automatically installs docker.io on boot and launches the pre-built Online Boutique loadgenerator:v0.10.7 container targeting FRONTEND_ADDR (USERS=10, RATE=1). Using the official Artifact Registry image avoids rebuilding the Docker image on the VM.

---
## 2. Advanced Steps

# TO DO => A VERIFIER report struct 
### Monitoring the application and the infrastructure

Prometheus collects metrics by regularly reading them from a web page, in a specific format. Many programs do not provide their metrics in this format. An exporter is a small program that reads the metrics of a component and translates them for Prometheus. Grafana then displays them as graphs.

Our monitoring stack uses two sources of this kind. The node exporter runs on every node and gives the resource usage of the machines, such as CPU, memory and disk. cAdvisor, which is built into the Kubernetes nodes, gives the resource usage of each container, which lets us follow each pod.

These metrics show how many resources a service uses, but not what it is doing. A dedicated exporter gives more specific information. For example, a Redis exporter would show the number of commands per second handled by the database that stores the shopping carts.

cAdvisor (Container Advisor) provides container users an understanding of the resource usage and performance characteristics of their running containers. It is a running daemon that collects, aggregates, processes, and exports information about running containers.
(ref: https://github.com/google/cadvisor)

![image](/google-cloud-project/Images/IMG3-load-generator.png)

![image](/google-cloud-project/Images/IMG4-load-generator.png)


### Performance evaluation

# TO DO
You should specify the methodology you will follow for running your performance evaluation. This includes:

- up to 800 clients 

    Defining the parameters of Locust to increase the number of clients sending requests in parallel.
    Considering creating multiple Locust instances to avoid being limited by the performance of the VM on which the load generator is running.

Your report should include graphs that present the main results you obtain, and an analysis of these results.

    Note that Locust allows you to collect the results of your experiments in a CSV file, for later analysis.

### Canary releases

# TO DO 
For this part, the first thing you have to do is modifying the code of the microservice to create a new version (v2). For simplicity, you can keep the code very similar to the one of the first version and simply modify a text string or value displayed to the end user (so that the change of version can be easily noticed when testing).

Then, you are asked to implement and test the following steps:

    Deploy the new version v2 so that it co-exists with the initial version v1 and modify the configuration to have 25% of the requests sent to v2.
        Describe in your report the methodology you use to check that the traffic is split correctly between v1 and v2. Note that the Kiali tool might be useful for this purpose.
    Extend your approach to be able to fully switch to v2 (and disable v1, once v2 has been successfully validated) without disrupting the applications (and the in-flight requests).

Suggestions to further extend the work on canary releases are described here.

## 3. Bonus Steps 

### Monitoring the application and the infrastructure

Collecting more specific metrics

Raising alerts

### Performance evaluation

identifying bottleneck => the frontend but not sure because need to check the traces in order to be sure 

### Canary releases

Identifying bottlenecks

### Review of recent publications 

