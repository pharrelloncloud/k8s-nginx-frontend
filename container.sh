#!/bin/env bash
# 1. Build the Docker image
# 2. Tag for Docker Hub
# 3. Push to Docker Hub
# 4. Start K8s Deployment
# 5. Watch deployment rollout

set -euo pipefail

if [ ! -x "$(command -v chromium-browser)" ]; then
  INSTALL_CHROMIUM=true
else
  INSTALL_CHROMIUM=false
fi

install_chromium(){
    sudo apt install chromium-browser -y 
}

install_chromium
if [ ! -x "$(command -v docker)" ] || [ ! -x "$(command -v minikube)" ] || [ ! -x "$(command -v kubectl)" ]; then
  echo "One or more required commands (docker, minikube, kubectl) are not installed. Installing them now..."
  INSTALL_REQS=true
else
  INSTALL_REQS=false
fi

installing_reqs(){
    if [ "$INSTALL_REQS" = true ]; then
        sudo apt update
        sudo apt install -y docker.io minikube kubectl
        sudo usermod -aG docker $USER
        newgrp docker
        sudo apt update
        sudo apt install chromium-browser -y

        echo "Required packages installed."
    fi
}
installing_reqs

read -p "Welcome to the Docker Image Builder Script! Press [ENTER] to continue."
read -p " What folder will this be in? " APP_FOLDER
if [ ! -d "$APP_FOLDER" ]; then
  echo "Folder $APP_FOLDER does not exist. Creating it..."
  mkdir -p "$APP_FOLDER"
else
  echo "Folder $APP_FOLDER already exists."
fi
cd "$APP_FOLDER"

echo "Currently in $(pwd)"
read -p "FROM what image? " FROM_IMAGE
read -p "What version of the image? " VERSION_IMAGE
read -p "Expose what Port? " EXPOSE_PORT
read -p "Any Commands? (seperated by a space) " COMMANDS
read -p "What is the name of this custom image? " APP_NAME
read -p "What tag will this custom image have? " IMAGE_VERSION

build_html() {
  echo "Creating default index.html..."
  echo "<h1>Hello from ${FROM_IMAGE} on Docker - Version: ${VERSION_IMAGE}</h1>" > index.html
}

read -p "Do you have a premade index.html file to use? (y/n) " INDEX_HTML_ANSWER

if [[ "$INDEX_HTML_ANSWER" == "y" || "$INDEX_HTML_ANSWER" == "Y" ]]; then
    read -p "Please provide the full path to your index.html file: " INDEX_HTML_PATH

    if [ -f "$INDEX_HTML_PATH" ]; then
        echo "Copying your index.html into project folder..."
        cp "$INDEX_HTML_PATH" "./index.html"
    else
        echo "File not found! Using default index.html instead."
        build_html
    fi
else
    echo "No premade index.html provided. Creating default one."
    build_html
fi

# Step 1: Build the Docker image

if docker image inspect "${APP_NAME}:${IMAGE_VERSION}" > /dev/null 2>&1; then
  echo "Docker image ${APP_NAME}:${IMAGE_VERSION} already exists. Overwriting..."
  docker rmi -f "${APP_NAME}:${IMAGE_VERSION}"
fi

touch Dockerfile
echo "FROM ${FROM_IMAGE}" > Dockerfile
echo "COPY index.html /usr/share/nginx/html" >> Dockerfile
echo "EXPOSE ${EXPOSE_PORT}" >> Dockerfile
if ! [[ "$EXPOSE_PORT" =~ ^[0-9]+$ ]] || [ "$EXPOSE_PORT" -lt 1 ] || [ "$EXPOSE_PORT" -gt 65535 ]; then
  echo "Error: $EXPOSE_PORT is not a valid port number."
  exit 1
fi

echo "CMD ${COMMANDS}" >> Dockerfile

docker build -t ${APP_NAME}:${IMAGE_VERSION} .

# Step 2: Tag for Docker Hub
read -p "what is your Docker Hub username? " DOCKERHUB_USERNAME
docker tag ${APP_NAME}:${IMAGE_VERSION} ${DOCKERHUB_USERNAME}/${APP_NAME}:${IMAGE_VERSION}

# Step 3: Push to Docker Hub
docker push ${DOCKERHUB_USERNAME}/${APP_NAME}:${IMAGE_VERSION}

# Step 4: Start K8s Deployment
if ! minikube status > /dev/null 2>&1; then
  echo "Minikube is not running. Starting Minikube..."
  minikube start
fi
read -p "What name for your deployment? " DEPLOY_NAME
touch ${DEPLOY_NAME}-deployment.yaml
read -p "How many replicas? " REPLICA_COUNT
cat <<EOF > ${DEPLOY_NAME}-deployment.yaml
apiVersion: apps/v1
kind: Deployment
metadata:
  name: ${DEPLOY_NAME}
spec:
  replicas: ${REPLICA_COUNT}
  selector:
    matchLabels:
      app: ${APP_NAME}
  template:
    metadata:
      labels:
        app: ${APP_NAME}
    spec:
      containers:
      - name: ${APP_NAME}
        image: ${DOCKERHUB_USERNAME}/${APP_NAME}:${IMAGE_VERSION}
        ports:
        - containerPort: ${EXPOSE_PORT}
EOF


read -p "What service type? (ClusterIP, NodePort, LoadBalancer) " SERVICE_TYPE
if [[ "$SERVICE_TYPE" != "ClusterIP" && "$SERVICE_TYPE" != "NodePort" && "$SERVICE_TYPE" != "LoadBalancer" ]]; then
  echo "Error: $SERVICE_TYPE is not valid. Must be ClusterIP, NodePort, or LoadBalancer."
  exit 1
fi

touch ${DEPLOY_NAME}-service.yaml
echo "apiVersion: v1" > ${DEPLOY_NAME}-service.yaml
echo "kind: Service" >> ${DEPLOY_NAME}-service.yaml
echo "metadata:" >> ${DEPLOY_NAME}-service.yaml
echo "  name: ${DEPLOY_NAME}-service" >> ${DEPLOY_NAME}-service.yaml
echo "spec:" >> ${DEPLOY_NAME}-service.yaml
echo "  type: ${SERVICE_TYPE}" >> ${DEPLOY_NAME}-service.yaml
echo "  selector:" >> ${DEPLOY_NAME}-service.yaml
echo "    app: ${APP_NAME}" >> ${DEPLOY_NAME}-service.yaml
echo "  ports:" >> ${DEPLOY_NAME}-service.yaml
echo "  - protocol: TCP" >> ${DEPLOY_NAME}-service.yaml
echo "    port: ${EXPOSE_PORT}" >> ${DEPLOY_NAME}-service.yaml
echo "    targetPort: ${EXPOSE_PORT}" >> ${DEPLOY_NAME}-service.yaml

kubectl apply -f ${DEPLOY_NAME}-deployment.yaml
kubectl apply -f ${DEPLOY_NAME}-service.yaml

sleep 15

kubectl get deployment ${DEPLOY_NAME}
kubectl get service ${DEPLOY_NAME}-service
kubectl get pods --selector=app=${APP_NAME}


read -p "Which local port to forward to 8080? " LOCAL_PORT

kubectl port-forward service/${DEPLOY_NAME}-service ${LOCAL_PORT}:${EXPOSE_PORT} &

sleep 3

chromium-browser http://127.0.0.1:${LOCAL_PORT}

# Step 5: Watch deployment rollout
read -p "Press [ENTER] to watch the deployment rollout."
kubectl rollout status deployment/${DEPLOY_NAME}
echo "Deployment of ${APP_NAME} is complete!"
read -p "Press [ENTER] to exit."


