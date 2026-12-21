# Canary release of productcatalogservice

Based on the Google tutorial istio-samples/istio-canary-gke.

## 1. Create v2

Clone the Online Boutique code:

```bash
git clone https://github.com/GoogleCloudPlatform/microservices-demo.git
cd microservices-demo/src/productcatalogservice
```

Change the code: rename a product.

```bash
sed -i 's/"name": "Sunglasses"/"name": "Watermelon Sunglasses"/' products.json
```

Build the new image and push it:

```bash
gcloud artifacts repositories create shop --repository-format=docker --location=europe-west12
gcloud auth configure-docker europe-west12-docker.pkg.dev
docker build -t europe-west12-docker.pkg.dev/[PROJECT_ID]/shop/productcatalog_v2 .
docker push europe-west12-docker.pkg.dev/[PROJECT_ID]/shop/productcatalog_v2
```

Put this image name in the `image:` line of `canary/productcatalog-v2.yaml`.

## 2. Deploy the canary

From `gke-terraform`:

```bash
ansible-playbook canary/deploy_canary.yml
```

It installs Istio, then deploys v2 and sends 25% of the requests to it.
