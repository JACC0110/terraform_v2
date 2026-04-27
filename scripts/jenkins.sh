#!/bin/bash -eux

exec > /var/log/jenkins-setup.log 2>&1

JENKINS_ADMIN_USER="${JENKINS_ADMIN_USER}"
JENKINS_ADMIN_PASSWORD="${JENKINS_ADMIN_PASSWORD}"
GITHUB_REPO="${GITHUB_REPO}"
REGISTRY_HOST="${REGISTRY_HOST}"

if [ "$(id -u)" -ne 0 ]; then
  exec sudo bash "$0" "$@"
fi

echo "Installing dependencies..."
dnf -y update
dnf -y install docker git java-17-amazon-corretto --allowerasing

systemctl enable --now docker
sleep 15

# Docker config
cat > /etc/docker/daemon.json <<EOF
{
  "insecure-registries": ["${REGISTRY_HOST}:5000"]
}
EOF

systemctl restart docker

docker rm -f jenkins || true
docker volume rm jenkins-data || true

echo "Starting Jenkins..."

mkdir -p /opt/jenkins/ref
mkdir -p /opt/jenkins/ref/plugins
mkdir -p /opt/jenkins/ref/jobs/appspringboot
mkdir -p /var/jenkins_home/jobs/appspringboot

chown -R 1000:1000 /opt/jenkins/ref
chown -R 1000:1000 /var/jenkins_home

PUBLIC_IP=$(curl -s http://checkip.amazonaws.com)

# Jenkins YAML
cat > /opt/jenkins/ref/jenkins.yaml <<EOF
jenkins:
  systemMessage: "Auto Jenkins"

  securityRealm:
    local:
      allowsSignup: false
      users:
        - id: "${JENKINS_ADMIN_USER}"
          password: "${JENKINS_ADMIN_PASSWORD}"

  authorizationStrategy:
    loggedInUsersCanDoAnything:
      allowAnonymousRead: false

unclassified:
  location:
    url: "http://$${PUBLIC_IP}:8080/"
EOF

# XML
cat > /var/jenkins_home/jobs/appspringboot/config.xml <<EOF
<?xml version='1.1' encoding='UTF-8'?>
<project>
  <actions/>
  <description>CI/CD appspringboot</description>

  <scm class="hudson.plugins.git.GitSCM">
    <configVersion>2</configVersion>
    <userRemoteConfigs>
      <hudson.plugins.git.UserRemoteConfig>
        <url>${GITHUB_REPO}</url>
      </hudson.plugins.git.UserRemoteConfig>
    </userRemoteConfigs>
    <branches>
      <hudson.plugins.git.BranchSpec>
        <name>*/main</name>
      </hudson.plugins.git.BranchSpec>
    </branches>
  </scm>

  <triggers>
    <com.cloudbees.jenkins.GitHubPushTrigger>
      <spec></spec>
    </com.cloudbees.jenkins.GitHubPushTrigger>
  </triggers>
  <builders>
    <hudson.tasks.Shell>
      <command>
chmod +x ./gradlew
./gradlew clean build
docker build -t $REGISTRY_HOST:5000/appspringboot:latest .
docker tag $REGISTRY_HOST:5000/appspringboot:latest \
           $REGISTRY_HOST:5000/appspringboot:develop
docker push $REGISTRY_HOST:5000/appspringboot:latest
docker push $REGISTRY_HOST:5000/appspringboot:develop
      </command>
    </hudson.tasks.Shell>
  </builders>

  <publishers>
    <hudson.tasks.junit.JUnitResultArchiver>
      <testResults>**/build/test-results/test/*.xml</testResults>
    </hudson.tasks.junit.JUnitResultArchiver>
  </publishers>
</project>
EOF

# plugins
cat > /opt/jenkins/ref/plugins.txt <<EOF
configuration-as-code
git
github
workflow-aggregator
docker-workflow
junit
EOF

docker run --rm \
  -v /opt/jenkins/ref:/usr/share/jenkins/ref \
  jenkins/jenkins:lts \
  bash -c "jenkins-plugin-cli --plugin-file /usr/share/jenkins/ref/plugins.txt"

cat > Dockerfile.jenkins <<EOF
FROM jenkins/jenkins:lts
USER root
RUN apt-get update && apt-get install -y docker.io
USER jenkins
EOF

docker build -t my-jenkins -f Dockerfile.jenkins .

docker run -d --name jenkins \
  -u root \
  --restart unless-stopped \
  -p 8080:8080 -p 50000:50000 \
  -v jenkins-data:/var/jenkins_home \
  -v /var/run/docker.sock:/var/run/docker.sock \
  -v /opt/jenkins/ref:/usr/share/jenkins/ref \
  -e CASC_JENKINS_CONFIG=/usr/share/jenkins/ref/jenkins.yaml \
  -e JENKINS_URL=http://$${PUBLIC_IP}:8080/ \
  -e JAVA_OPTS=-Djenkins.install.runSetupWizard=false \
  my-jenkins

sleep 30

docker exec jenkins mkdir -p /var/jenkins_home/jobs/appspringboot

docker cp /var/jenkins_home/jobs/appspringboot/config.xml \
  jenkins:/var/jenkins_home/jobs/appspringboot/config.xml

docker restart jenkins