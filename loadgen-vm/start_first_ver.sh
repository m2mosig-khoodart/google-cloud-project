#!/bin/bash
apt-get update
apt-get install -y docker.io
docker run -d --name loadgen -e FRONTEND_ADDR=${ip} -e USERS=10 -e RATE=1 us-central1-docker.pkg.dev/online-boutique-ci/microservices-demo/loadgenerator:v0.10.7
