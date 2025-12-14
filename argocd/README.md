# ArgoCD Installation and Configuration Guide

This directory contains everything needed to install and manage ArgoCD on your Kubernetes cluster in a clean, isolated manner that won't interfere with your learning process.

## Overview

ArgoCD is installed in its own dedicated namespace (`argocd`) to keep it completely isolated from your other workloads. This approach ensures:

✅ **Isolation**: ArgoCD runs in its own namespace  
✅ **Non-intrusive**: Doesn't interfere with your learning projects  
✅ **Easy Management**: Simple install/uninstall scripts  
✅ **Stable Configuration**: Uses official ArgoCD Helm charts from the stable repository  
✅ **Learning-Friendly**: Customized for a learning environment  

## Directory Structure

```
argocd/
├── values/
│   ├── argocd-values.yaml         # Helm chart custom values
│   └── argocd-ingress.yaml        # Ingress configuration
└── README.md                      # This file

Note: Installation scripts are in /scripts/ directory
```

## Prerequisites

Before installing ArgoCD, ensure you have:

1. **kubectl** - Installed and configured to access your cluster
2. **Helm 3.x** - Installed on your system
3. **A running Kubernetes cluster** - Created using the Kind cluster scripts
4. **Internet connectivity** - To download images and Helm charts

### Verify Prerequisites

```bash
# Check kubectl
kubectl version --short

# Check Helm
helm version --short

# Check cluster connectivity
kubectl cluster-info
```

## Quick Start

### 1. Install ArgoCD

```bash
bash scripts/argocd-install.sh
```

This script will:
- ✅ Verify all prerequisites (kubectl, Helm, cluster connectivity)
- ✅ Create the `argocd` namespace
- ✅ Add the official ArgoCD Helm repository
- ✅ Install ArgoCD using customized values
- ✅ Wait for all deployments to be ready
- ✅ Display access credentials and URLs

### 3. Access ArgoCD

After installation, the script displays:
- **Access URL**: Where to open the ArgoCD web UI
- **Admin Username**: `admin`
- **Admin Password**: The initial auto-generated password

#### Port Forward Method (Recommended for local development)

```bash
kubectl port-forward -n argocd svc/argocd-server 8080:443 &
```

Then open in browser: `https://localhost:8080`

#### Get Admin Password

```bash
kubectl -n argocd get secret argocd-initial-admin-secret -o jsonpath="{.data.password}" | base64 -d; echo
```

#### Using ArgoCD CLI

```bash
# Login with ArgoCD CLI
argocd login localhost:8080 --insecure --username admin --password <your-password>

# List clusters
argocd cluster list

# List applications
argocd app list
```

## Installation Configuration

The installation uses customized Helm values defined in `argocd-values.yaml`. Key features:

### Namespace Isolation
- ArgoCD runs in the `argocd` namespace
- Completely isolated from other workloads
- Easy to remove without affecting your applications

### Lightweight Resource Usage
- Optimized for learning environments
- Resource requests and limits configured
- No unnecessary components (Dex, Notifications disabled)

### Security Features
- HTTPS enabled by default
- Authentication enabled
- Service exposed as NodePort for local access

### Customizable
Edit `argocd-values.yaml` to customize:
- Resource limits/requests
- Storage size
- UI domain
- Authentication settings

## Management Commands

### Check ArgoCD Status

```bash
# View all ArgoCD resources
kubectl get all -n argocd

# Check deployment status
kubectl rollout status deployment/argocd-server -n argocd

# View logs
kubectl logs -f deployment/argocd-server -n argocd
```

### Verify Installation

```bash
# Check if all pods are running
kubectl get pods -n argocd

# Expected output:
# NAME                                             READY   STATUS
# argocd-application-controller-xxxxx              1/1     Running
# argocd-dex-server-xxxxx                          1/1     Running
# argocd-redis-xxxxx                               1/1     Running
# argocd-repo-server-xxxxx                         1/1     Running
# argocd-server-xxxxx                              1/1     Running
```

### Restart ArgoCD

```bash
kubectl rollout restart deployment/argocd-server -n argocd
kubectl rollout restart deployment/argocd-application-controller -n argocd
```

### View ArgoCD Version

```bash
kubectl exec -it -n argocd deployment/argocd-server -- argocd version
```

## Uninstallation

To completely remove ArgoCD from your cluster:

```bash
bash scripts/argocd-uninstall.sh
```

This script will:
- ✅ Uninstall the ArgoCD Helm release
- ✅ Optionally delete the `argocd` namespace
- ✅ Clean up all associated resources

## Learning Path

### Step 1: Basic Navigation
1. Install ArgoCD
2. Access the web UI
3. Explore the dashboard
4. Review the default Application/Project resources

### Step 2: Deploy a Test Application
1. Create a simple test application using ArgoCD
2. Point it to a Git repository
3. Observe synchronization status

### Step 3: Explore GitOps Concepts
1. Modify manifests in your Git repo
2. Observe automatic synchronization
3. Test manual sync options

### Step 4: Advanced Features
1. Create custom projects
2. Set up repository connections
3. Implement RBAC policies
4. Configure webhooks for CI/CD integration

## Troubleshooting

### ArgoCD Won't Start

**Issue**: Pods in `CrashLoopBackOff` state

**Solution**:
```bash
# Check pod logs
kubectl logs -n argocd <pod-name>

# Check events in namespace
kubectl describe pod -n argocd <pod-name>

# Try reinstalling
bash scripts/argocd-uninstall.sh
bash scripts/argocd-install.sh
```

### Cannot Access UI

**Issue**: Connection refused or timeout

**Solution**:
```bash
# Ensure port-forward is running
kubectl port-forward -n argocd svc/argocd-server 8080:443

# Or use the NodePort directly
kubectl get svc -n argocd argocd-server -o jsonpath='{.spec.ports[0].nodePort}'
```

### Forgot Admin Password

**Solution**: Reset the initial admin secret
```bash
# This will regenerate the initial admin secret
kubectl -n argocd patch secret argocd-secret \
  -p '{"data": {"admin.password": null, "admin.passwordMtime": null}}'

# Restart the server pod
kubectl rollout restart deployment/argocd-server -n argocd

# Get new password
kubectl -n argocd get secret argocd-initial-admin-secret -o jsonpath="{.data.password}" | base64 -d
```

### Storage Issues

**Issue**: PVC stuck in `Pending` state

**Solution**:
```bash
# Check PVC status
kubectl get pvc -n argocd

# Check available storage classes
kubectl get sc

# If no storage class exists, edit argocd-values.yaml and set:
# persistence:
#   enabled: false
```

## Resources and Documentation

- **Official ArgoCD Documentation**: https://argo-cd.readthedocs.io/
- **ArgoCD Helm Chart**: https://github.com/argoproj/argo-helm
- **ArgoCD GitHub**: https://github.com/argoproj/argo-cd
- **GitOps Principles**: https://www.gitops.tech/
- **Kubernetes Documentation**: https://kubernetes.io/docs/

## Next Steps

After successfully installing ArgoCD:

1. **Create your first application**: Use ArgoCD to deploy a sample app
2. **Connect to a Git repository**: Set up a repository connection
3. **Explore the CLI**: Use `argocd` command-line tool
4. **Learn about Sync Strategies**: Understand auto-sync vs manual sync
5. **Implement GitOps workflows**: Make deployment decisions based on Git

## Common Use Cases

### Deploying from a Git Repository
```bash
argocd app create my-app \
  --repo https://github.com/your-repo/k8s-manifests \
  --path ./ \
  --dest-server https://kubernetes.default.svc \
  --dest-namespace default
```

### Monitoring Application Health
```bash
# Watch application status
argocd app get my-app

# Sync application
argocd app sync my-app

# Auto-sync settings
argocd app set my-app --sync-policy automated
```

## Notes for Learning

- **Data Persistence**: The ArgoCD persistent volume will be preserved across pod restarts
- **Network**: ArgoCD communicates with the cluster API server and external Git repositories
- **Security**: Default auth is enabled; change password after first login
- **Isolation**: All ArgoCD resources are contained in the `argocd` namespace
- **Cleanup**: Simply uninstall ArgoCD without affecting your test applications

## Support and Help

For issues or questions:

1. Check ArgoCD pod logs: `kubectl logs -n argocd <pod-name>`
2. Review troubleshooting section above
3. Visit official ArgoCD documentation
4. Check GitHub issues: https://github.com/argoproj/argo-cd/issues

---

**Happy Learning with ArgoCD! 🚀**
