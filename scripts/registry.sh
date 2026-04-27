#!/bin/bash -eux

dnf -y update
dnf -y install docker

systemctl enable --now docker

docker run -d --name registry \
  -p 5000:5000 \
  --restart always \
  registry:2
