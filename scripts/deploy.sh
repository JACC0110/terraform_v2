#!/bin/bash
set -eux

REGISTRY_HOST="${REGISTRY_HOST}"
GITHUB_REPO="https://github.com/JACC0110/appspringboot"
RUNNER_TOKEN="${RUNNER_TOKEN}"

# UPDATE + DEPENDENCIAS
dnf -y update
dnf -y install docker git curl tar icu --allowerasing
# instalar compose manualmente
mkdir -p /usr/libexec/docker/cli-plugins
curl -SL https://github.com/docker/compose/releases/download/v2.27.0/docker-compose-linux-x86_64 \
-o /usr/libexec/docker/cli-plugins/docker-compose
chmod +x /usr/libexec/docker/cli-plugins/docker-compose

# DOCKER
systemctl enable --now docker

# Permisos docker
usermod -aG docker ec2-user

# Configurar registry insecure
cat > /etc/docker/daemon.json <<EOF
{
  "insecure-registries": ["$REGISTRY_HOST:5000"]
}
EOF

systemctl restart docker

chmod 666 /var/run/docker.sock

# VARIABLES PARA DOCKER COMPOSE
echo "REGISTRY_HOST=$REGISTRY_HOST" > /home/ec2-user/registry.env
chown ec2-user:ec2-user /home/ec2-user/registry.env

# DOCKER COMPOSE FILE
cat > /home/ec2-user/docker-compose.yml <<'EOF'
version: "3.9"

services:
  app-dev:
    image: ${REGISTRY_HOST}:5000/appspringboot:develop
    container_name: app-dev
    ports:
      - "8081:8080"
    restart: always

  app-prod:
    image: ${REGISTRY_HOST}:5000/appspringboot:latest
    container_name: app-prod
    ports:
      - "8082:8080"
    restart: always

  postgres:
    image: postgres:15
    container_name: postgres
    environment:
      POSTGRES_USER: user
      POSTGRES_PASSWORD: password
      POSTGRES_DB: testdb
    ports:
      - "5432:5432"
    restart: always

  adminer:
    image: adminer
    container_name: adminer
    ports:
      - "8083:8080"
    restart: always
EOF

chown ec2-user:ec2-user /home/ec2-user/docker-compose.yml

# GITHUB RUNNER
cd /home/ec2-user
mkdir -p actions-runner
cd actions-runner

# Descargar runner
curl -fL -o actions-runner.tar.gz \
https://github.com/actions/runner/releases/download/v2.322.0/actions-runner-linux-x64-2.322.0.tar.gz

# Extraer
tar xzf actions-runner.tar.gz

# Permisos
chown -R ec2-user:ec2-user /home/ec2-user/actions-runner

# Dependencias internas
sudo -u ec2-user ./bin/installdependencies.sh || true

echo "TOKEN: $RUNNER_TOKEN"
echo "REPO: $GITHUB_REPO"
whoami
pwd 
ls -la

# Configurar runner
sudo -u ec2-user bash -c "
cd /home/ec2-user/actions-runner
./config.sh \
  --url $GITHUB_REPO \
  --token $RUNNER_TOKEN \
  --unattended \
  --name $(hostname) \
  --labels ec2,self-hosted \
  --work _work \
  --replace
"

# Ejecutar runner
sudo ./svc.sh install
sudo ./svc.sh start