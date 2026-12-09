# GitOps on GKE: Terraform, Helm and Argo CD

A small Node.js app running on Google Kubernetes Engine. Terraform builds the infrastructure, Helm packages the app, and Argo CD keeps the cluster in sync with Git.

## Architecture

```mermaid
flowchart LR
    dev([Developer])
    user([User])

    subgraph git[GitHub]
        chart[Helm chart]
    end

    subgraph gcp[Google Cloud]
        registry[(Artifact Registry)]
        lb[Load Balancer]
        nat[Cloud NAT]

        subgraph vpc[VPC with private GKE nodes]
            argo[Argo CD]
            subgraph ns[hello namespace]
                svc[Service]
                pods[Deployment: 3 pods]
                cfg[ConfigMap and Secret]
            end
        end
    end

    dev -- terraform apply --> gcp
    dev -- docker push --> registry
    dev -- git push --> chart
    argo -- watches --> chart
    argo -- syncs --> ns
    registry -- image pull --> pods
    cfg -- env vars --> pods
    user -- HTTP :80 --> lb --> svc -- :3000 --> pods
    vpc -- outbound only --> nat
```

**Flow:** push a chart change to Git, Argo CD detects it, renders the Helm chart and applies it to the cluster. Manual changes made with `kubectl` are reverted, and resources removed from Git are pruned.

## What Terraform creates

| Resource | Details |
|---|---|
| VPC and subnet | Custom mode, with separate ranges for nodes, pods and services |
| Cloud Router and NAT | Outbound internet access for private nodes |
| GKE cluster | Zonal, VPC-native, private nodes, Workload Identity |
| Node pool | `e2-medium`, autoscaling 1 to 3, auto-repair and auto-upgrade |
| Service account | Dedicated to nodes, with only the roles they need |
| Artifact Registry | Private Docker repository |

## Repository layout

```
gcp-infra/              Terraform for the network, cluster, IAM and registry
kube-app/app/           Node.js (Express) app with a /healthz endpoint
kube-app/Dockerfile     Container image
kube-app/charts/hello/  Helm chart: Deployment, Service, ConfigMap
kube-app/argocd/        Argo CD Application
```

## Setup

You need a GCP project with billing enabled, plus `gcloud`, `terraform`, `kubectl` and Docker. These resources cost money while they run.

**1. Create the infrastructure**

```bash
gcloud auth application-default login
cd gcp-infra
cp terraform.tfvars.example terraform.tfvars   # set project_id and master_authorized_cidr
terraform init
terraform apply
```

`master_authorized_cidr` defaults to `0.0.0.0/0`. Set it to your own IP to restrict access to the Kubernetes API.

Then run the command shown in the `get_credentials_command` output to configure `kubectl`.

**2. Build and push the image**

```bash
cd ../kube-app
gcloud auth configure-docker us-central1-docker.pkg.dev
docker build --platform linux/amd64 -t <registry_url>/hello-kes:v1 .
docker push <registry_url>/hello-kes:v1
```

Set `image.repository` in `charts/hello/values.yaml` to match.

**3. Create the namespace and secret**

The secret is created by hand and never stored in Git.

```bash
kubectl create namespace hello
kubectl create secret generic hello-secret -n hello --from-literal=API_KEY=<value>
```

**4. Install Argo CD and deploy**

```bash
kubectl create namespace argocd
kubectl apply -n argocd --server-side -f https://raw.githubusercontent.com/argoproj/argo-cd/stable/manifests/install.yaml
```

Before applying the Application, set `repoURL` and `path` in `argocd/hello-app.yaml` to your repository. For this one:

```yaml
repoURL: https://github.com/slama34849/lamas-gitops.git
path: kube-app/charts/hello
```

```bash
kubectl apply -f argocd/hello-app.yaml
kubectl get service hello -n hello   # wait for the external IP
```

## Clean up

```bash
kubectl delete -f argocd/hello-app.yaml
kubectl delete namespace hello   # removes the load balancer
cd ../gcp-infra && terraform destroy
```

## Next steps

- CI pipeline to build the image and update the tag in `values.yaml`
- Remote Terraform state in a Cloud Storage bucket
