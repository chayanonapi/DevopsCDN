# 🎬 HLS/DASH Streaming Platform on K3s with Varnish & APISIX

## 📌 Project Overview

This project implements a local Kubernetes (K3s) streaming architecture that serves HLS and DASH media content through:

- Nginx (Origin Server)
- Varnish (Caching Layer)
- Apache APISIX (API Gateway)
- Observability Stack (Vector + VictoriaMetrics + Grafana)
- GitOps Deployment via ArgoCD

The system demonstrates:
- HTTP caching strategies
- Layer 7 routing
- Observability and metrics collection
- CI/CD automation
- Streaming validation

---

## 🏗️ Architecture Overview
Traffic come from the architecture below
- Client (VLC / Browser)
- Apisix Gateway
- Varnish-HLS Varnish-DASH
- Nginx Origin
- Media Files (HLS/DASH)


---

## 1. Install Virtual box with image

virtual box Install
[Virtual box](https://www.virtualbox.org/)

Download Ubantu image v22.04
[Ubantu 22.04](https://releases.ubuntu.com/jammy/)

## ⚙️ 2. Cluster Setup inside VM

### Install K3s

```bash
curl -sfL https://get.k3s.io | sh -
```

Verify node
```bash
kubectl get nodes
```

Propose Kubeconfig
```bash
mkdir -p ~/.kube
sudo cp /etc/rancher/k3s/k3s.yaml ~/.kube/config
sudo chown $USER:$USER ~/.kube/config
chmod 600 ~/.kube/config
export KUBECONFIG=~/.kube/config
```

### intall Helm
 Install
```bash
curl https://raw.githubusercontent.com/helm/helm/main/scripts/get-helm-3 | bash
```

Verify
```bash
helm version
```

## 2. Prepare media Files

### Download MP4 Files
```bash
curl -L -o bigbuckbunny.mp4 \
https://download.blender.org/peach/bigbuckbunny_movies/BigBuckBunny_720p30.mp4
```

### Convert to .mpd and .m3u8

- Convert to HLS (.m3u8)
```bash
ffmpeg -i bigbuckbunny.mp4 \
  -c:v libx264 -c:a aac \
  -hls_time 6 \
  -hls_list_size 0 \
  -f hls playlist.m3u8
```

- Convert to DASH (.mpd)
```bash
ffmpeg -i bigbuckbunny.mp4 \
  -map 0 \
  -c:v libx264 -c:a aac \
  -f dash \
  manifest.mpd
```

- Put it in home directories ~/media/hls/movie1/playlist.m3u8 and ~/media/dash/movie1/manifest.mpd

## 3. Deploy Kubernetes manifest file 
### Clone the project from git 
```bash
git clone https://gitlab.com/chayanon.api-group/devopscdnn
```

### Apply all yaml file in k8s

```bash
kubectl apply -f k8s/ -n streaming
```

### Apply varnish-vcl file (default.vcl)
```bash
kubectl create configmap varnish-vcl \
  --from-file=default.vcl \
  -n streaming
```

## 4. Configure Apisix route

### Download Apisix route via helm
```bash
helm repo add apisix https://charts.apiseven.com
helm repo update
helm install apisix apisix/apisix \
  --namespace streaming \
  --set gateway.type=NodePort
```

### Configure route

```bash
kubectl port-forward svc/apisix-admin 9180:9180 -n streaming
```

### Implement route for both hls and dash

```bash
curl http://127.0.0.1:9180/apisix/admin/routes/1 \
  -H "X-API-KEY: edd1c9f034335f136f87ad84b625c8f1\
  -X PUT \
  -d '{
    "uri": "/hls/*",
    "upstream": {
      "type": "roundrobin",
      "nodes": {
        "varnish-hls.streaming.svc.cluster.local:80": 1
      }
    }
  }'
```
```bash
curl http://127.0.0.1:9180/apisix/admin/routes/2 \
  -H "X-API-KEY: edd1c9f034335f136f87ad84b625c8f1\
  -X PUT \
  -d '{
    "uri": "/dash/*",
    "upstream": {
      "type": "roundrobin",
      "nodes": {
        "varnish-dash.streaming.svc.cluster.local:80": 1
      }
    }
  }'
```

### Validate result through VLC player

HLS:
```bash
http://node-ip:Apisix-route-port/hls/movie1/playlist.m3u8
```

DASH:
```bash
http://node-ip:Apisix-route-port/dash/movie1/manifest.mpd
```

## 5. Observability Stack

### Install Prometheus, Grafana, and VictoriaMetrics
```bash
helm repo add prometheus-community https://prometheus-community.github.io/helm-charts
helm repo add grafana https://grafana.github.io/helm-charts
helm repo add vm https://victoriametrics.github.io/helm-charts
helm repo update
```

```bash
kubectl create namespace monitoring
```

```bash
helm install monitoring prometheus-community/kube-prometheus-stack \
  -n monitoring
helm install vmcluster vm/victoria-metrics-single \
  -n monitoring
helm install grafana grafana/grafana \
  -n monitoring
```

### Apply all yaml file in Observability folder

```bash
kubectl apply -f observability/ -n monitoring
```

## 6. Configure ArgoCD to make it auto Deploy

### Install ArgoCD

```bash
kubectl create namespace argocd
```

```bash
kubectl apply -n argocd -f \
https://raw.githubusercontent.com/argoproj/argo-cd/stable/manifests/install.yaml
```

### Apply argo.yaml file
Apply this file so ArgoCD may know which repository url need to observe and also which name space you want to deploy (modified this file to match with your configuration)

```bash
kubectl apply -f argocd/ -n argocd
```