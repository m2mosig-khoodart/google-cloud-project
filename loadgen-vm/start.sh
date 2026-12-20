#!/bin/bash
apt-get update
apt-get install -y docker.io
mkdir ./results

for users in 5 25 50 100 200
do
  echo "$users users: $(date)" >> /results/times.txt
  docker run --rm -v /results:/results -e FRONTEND_ADDR=${ip} -e USERS=$users -e RATE=10 -e LOCUST_RUN_TIME=5m -e LOCUST_CSV=/results/users_$users us-central1-docker.pkg.dev/online-boutique-ci/microservices-demo/loadgenerator:v0.10.7
  sleep 60
done

echo "finished: $(date)" >> /results/times.txt
