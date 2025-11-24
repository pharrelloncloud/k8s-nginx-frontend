# k8s-nginx-frontend

## 🚀 Nginx Kubernetes Auto-Build & Deployment Pipeline -By Pharrell Knight  

This project automates the full workflow of:  

Building a Docker image  
  
Tagging and pushing it to Docker Hub  
  
Deploying it to Kubernetes (Minikube)  
  
Automatically updating deployments when the image changes  
  
Port-forwarding the service  
  
Opening the app in Chromium  
  
It is designed for quick testing and DevOps learning workflows.  
  
## 📁 Project Structure  

project-folder/  
│  
├── index.html                # Your web app content that you can update or test   
├── Dockerfile                # Auto-generated via script  
├── <deployment-name>-deployment.yaml  
├── <deployment-name>-service.yaml  
└── container.sh                 # Automation script  

## 🧰 Requirements

The script will automatically install the following if missing:  
  
Docker  
  
Minikube  
  
Kubectl  
  
Chromium browser  

## ⚙️ How the Script Works
1. Build the Docker Image  

The script prompts you for:  

Base image (e.g., nginx)  

Image version  

Exposed port  

Commands (e.g., nginx -g "daemon off;")  

Name of the image  

Tag version  

Then it generates a Dockerfile:  
FROM nginx  
COPY index.html /usr/share/nginx/html  
EXPOSE 80  
CMD nginx -g "daemon off;"  
  
And builds it:  
docker build -t <image-name>:<tag> .  

2. Push to Docker Hub  

The script tags and pushes the image:  

docker tag <image>:<tag> <username>/<image>:<tag>  
docker push <username>/<image>:<tag>  

3. Create Kubernetes Deployment  

It generates a deployment YAML:  

apiVersion: apps/v1  
kind: Deployment  
metadata:  
  name: <DEPLOY_NAME>  
spec:  
  replicas: <REPLICA_COUNT>  
  selector:  
    matchLabels:  
      app: <APP_NAME>  
  template:  
    metadata:  
      labels:  
        app: <APP_NAME>  
    spec:  
      containers:  
      - name: <APP_NAME>  
        image: <DOCKERHUB_USERNAME>/<APP_NAME>:<IMAGE_VERSION>  
        ports:  
        - containerPort: <EXPOSE_PORT>  

Then applies it:  
kubectl apply -f <deployment-name>-deployment.yaml  

4. Create Kubernetes Service  

The script supports:  

ClusterIP  

NodePort  

LoadBalancer  

apiVersion: v1  
kind: Service  
metadata:  
  name: <DEPLOY_NAME>-service  
spec:  
  type: NodePort  
  selector:  
    app: <APP_NAME>  
  ports:  
  - protocol: TCP  
    port: <EXPOSE_PORT>  
    targetPort: <EXPOSE_PORT>  

kubectl apply -f <deployment-name>-service.yaml  

5. Validation Commands  

The script runs:  
kubectl get deployment ${DEPLOY_NAME}  
kubectl get service ${DEPLOY_NAME}-service  
kubectl get pods --selector=app=${APP_NAME}  

6. Accessing Your App  

You choose a port, then the script sets up:  

kubectl port-forward service/<DEPLOY_NAME>-service <LOCAL_PORT>:<EXPOSE_PORT> &  

chromium-browser http://127.0.0.1:<LOCAL_PORT>  

## 🎉 Summary  

This automation:  

Builds Docker images  

Pushes to Docker Hub  

Deploys to Kubernetes  

Applies labels  

Opens your app in the browser  

Supports updates using kubectl set image  





