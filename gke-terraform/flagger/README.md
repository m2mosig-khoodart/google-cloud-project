# Automated canary with Flagger

Based on "Automated canary deployments with Flagger and Istio".
Flagger moves the traffic to the new version step by step, checks its metrics,
and promotes it (or rolls it back) automatically.

All commands are run from `gke-terraform`. Replace `[PROJECT_ID]` with the correct project ID.

## Files

* `deploy_flagger.yml`: installs Istio's Prometheus, Flagger and its load tester, then creates the Canary
* `productcatalog-canary.yaml`: the Canary resource for productcatalogservice

## Before start
 If the Istio tutorial canary is still running, remove it, because Flagger creates its own
  VirtualService, DestinationRule and deployments:

```bash
kubectl delete -f canary/vs-split-traffic.yaml -f canary/destinationrule.yaml -f canary/productcatalog-v2.yaml --ignore-not-found
kubectl get pods -l app=productcatalogservice     # only one pod left
```

## Run Flagger

```bash
ansible-playbook flagger/deploy_flagger.yml
kubectl get canaries        # wait for STATUS: Initialized
```

## Release v2

Change the image of the deployment, Flagger does the rest:

```bash
kubectl set image deployment/productcatalogservice server=europe-west12-docker.pkg.dev/[PROJECT_ID]/shop/productcatalog_v2
```

## Check that it works

Follow the rollout (weight 5% -> 50%, then promotion, about 5 minutes):

```bash
kubectl get canaries -w
kubectl describe canary productcatalogservice | tail -15
```

## Remove Flagger

```bash
kubectl delete -f flagger/productcatalog-canary.yaml
helm uninstall flagger -n istio-system
helm uninstall flagger-loadtester -n default
```