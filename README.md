# ArgoCD with Kubernetes (Kind) - Complete Setup Guide

A production-ready learning environment for ArgoCD and Kubernetes. Includes a local Kind cluster with persistent backup/restore, automatic password rotation, and GitOps workflows.

---

## 📋 Prerequisites

Ensure you have installed:
- **Docker Desktop** (with Docker daemon running)
- **kind** - Kubernetes in Docker (`brew install kind`)
- **kubectl** - Kubernetes CLI (`brew install kubectl`)
- **helm** - Package manager for Kubernetes (`brew install helm`)
- **htpasswd** - Apache utilities for password hashing (`brew install httpd`)

Verify installation:
```bash
docker --version && kind --version && kubectl version --client && helm version
```

---

## 🚀 Quick Start (3 Steps)

### Step 1: Start the Cluster

**For first-time setup:**
```bash
bash scripts/cluster-start.sh
# When prompted, enter cluster name: argocd-kind-cluster
```

**For subsequent starts with auto-restore:**
```bash
bash scripts/start-cluster-with-restore.sh
# Or restore a specific backup:
bash scripts/start-cluster-with-restore.sh initial-setup
```

Verify cluster is running:
```bash
kubectl cluster-info
kubectl get nodes  # Should show 3 nodes (1 control-plane, 2 workers)
```

### Step 2: Install ArgoCD

```bash
bash scripts/argocd-install.sh
```

This installs:
- ArgoCD server, repo server, application controller
- Redis for caching
- All required components in `argocd` namespace

Verify installation:
```bash
kubectl -n argocd get pods  # All pods should show 1/1 Running
```

### Step 3: Access ArgoCD UI

**Start port-forward:**
```bash
kubectl -n argocd port-forward svc/argocd-server 8080:443 --address=127.0.0.1 &
```

**Open in browser:**
- URL: `https://localhost:8080`
- Username: `admin`
- Password: Check `.env` file (`ARGOCD_PASSWORD`)

---

## 📁 Repository Structure

```
argocd-with-k8s/
├── .env                           # Credentials & configuration (DO NOT COMMIT)
├── README.md                      # This file
├── LICENSE                        # MIT License
│
├── argocd/
│   └── values/
│       ├── argocd-values.yaml    # Helm values
│       └── argocd-ingress.yaml   # Ingress configuration
│
├── kind/
│   └── config/
│       └── kind-cluster.yaml     # Cluster configuration
│
├── scripts/                       # All automation scripts (12 total)
│   ├── cluster-start.sh          # Start Kind cluster
│   ├── cluster-stop.sh           # Stop Kind cluster
│   ├── argocd-install.sh         # Install ArgoCD on cluster
│   ├── argocd-uninstall.sh       # Remove ArgoCD
│   ├── backup-argocd.sh          # Backup configurations & secrets
│   ├── restore-argocd.sh         # Restore from backup + rotate password
│   ├── rotate-argocd-password.sh # Manual password rotation
│   ├── start-cluster-with-restore.sh   # Start cluster + restore
│   ├── stop-cluster-with-backup.sh     # Stop cluster + backup
│   ├── load-env.sh               # Load .env variables
│   ├── detect-host-ip.sh         # Detect machine IP
│   └── test-argocd.sh            # Test ArgoCD connectivity
│
└── backups/                       # Backup storage
    └── initial-setup/            # Example backup structure
```

---

## 🔧 Common Operations

### Start with Backup & Restore

Automatically backup configurations before stopping, then restore on startup:

```bash
# Stop cluster with automatic backup
bash scripts/stop-cluster-with-backup.sh

# Later, start cluster with automatic restore (new password assigned)
bash scripts/start-cluster-with-restore.sh <backup-name>
```

### Manual Backup

Create a backup of current ArgoCD state:

```bash
bash scripts/backup-argocd.sh my-backup-name
# Creates: backups/my-backup-name/
```

Backup includes:
- ArgoCD configurations (applications, projects, repositories)
- All secrets (repository credentials, TLS certs, encryption keys)
- Helm release metadata

### Manual Restore

Restore from a backup (includes automatic password rotation):

```bash
bash scripts/restore-argocd.sh initial-setup
# New password will be displayed in output
# Update .env file with the new password
```

### Password Management

**Automatic Rotation (on restore):**
- Triggered automatically when running `scripts/restore-argocd.sh`
- Generates new random password
- Updates Kubernetes secret
- Restarts ArgoCD server

**Manual Rotation (anytime):**
```bash
# Generate random password
bash scripts/rotate-argocd-password.sh

# Or set specific password
bash scripts/rotate-argocd-password.sh "MyNewPassword123"
```

After rotation, update `.env`:
```bash
ARGOCD_PASSWORD=<new-password>
```

---

## 🔐 Credentials & Configuration

### .env File Format

```dotenv
# ArgoCD Admin Credentials
ARGOCD_USERNAME=admin
ARGOCD_PASSWORD=admin123
ARGOCD_SERVER=localhost:8080

# Kubernetes
ARGOCD_NAMESPACE=argocd
ARGOCD_PORT=8080
```

### Security Notes

- ✅ `.env` is in `.gitignore` - NEVER commit credentials to git
- ✅ Passwords are bcrypt-hashed in Kubernetes secrets
- ✅ Auto-rotate passwords on every restore
- ✅ Use HTTPS (port 443) for all connections
- ⚠️ Keep `.env` file secure and don't share it

---

## 📊 Backup & Restore Details

### What Gets Backed Up?

```
✅ All ArgoCD configurations:
   - Applications
   - Projects
   - Repositories
   - RBAC config
   - Command parameters

✅ All Kubernetes secrets:
   - Repository credentials
   - TLS certificates
   - Encryption keys
   - Admin password hash

❌ NOT backed up:
   - Cluster node data
   - Docker images
   - Application state/data
```

### Restore Workflow

1. Cluster starts
2. Restore waits for ArgoCD to be ready
3. Restores all namespaces
4. Restores all secrets (repositories, credentials)
5. **Rotates admin password** (new random password)
6. Restores projects, repositories, applications
7. Displays new credentials
8. Server is ready to use

---

## 🧪 Testing & Troubleshooting

### Test ArgoCD Connectivity

```bash
bash scripts/test-argocd.sh
```

Or manual test:
```bash
# Get token
TOKEN=$(curl -sk -X POST https://localhost:8080/api/v1/session \
  -H "Content-Type: application/json" \
  -d '{"username":"admin","password":"admin123"}' | grep -o '"token":"[^"]*"' | cut -d'"' -f4)

# List applications
curl -sk -H "Authorization: Bearer $TOKEN" https://localhost:8080/api/v1/applications
```

### Common Issues

**Port-forward not working:**
```bash
# Kill existing port-forward
pkill -f "port-forward"

# Restart with HTTPS port
kubectl -n argocd port-forward svc/argocd-server 8080:443 --address=127.0.0.1 &
```

**Pod stuck in CrashLoopBackOff:**
```bash
# Check logs
kubectl -n argocd logs deployment/argocd-server --tail=50

# Delete and let helm reinstall
kubectl -n argocd delete deployment argocd-server
bash scripts/argocd-install.sh
```

**Cannot login with password:**
```bash
# Verify password in .env file matches Kubernetes secret
grep ARGOCD_PASSWORD .env

# Reset password manually
bash scripts/rotate-argocd-password.sh "NewPassword123"
```

**Cluster won't start:**
```bash
# Check if Kind is running
kind get clusters

# Check Docker
docker ps

# Try delete and restart
kind delete cluster --name argocd-kind-cluster
bash scripts/cluster-start.sh
```

---

## 🔄 Full Workflow Example

### Development Cycle

```bash
# 1. Start fresh cluster
bash scripts/cluster-start.sh

# 2. Install ArgoCD
bash scripts/argocd-install.sh

# 3. Configure repositories and applications (manually via UI)

# 4. Stop and backup configuration
bash scripts/stop-cluster-with-backup.sh my-work-v1

# 5. Later, restore everything (with password rotation)
bash scripts/start-cluster-with-restore.sh my-work-v1

# 6. Update .env with new password from output

# 7. Access UI at https://localhost:8080
```

### Production-like Testing

```bash
# Create initial backup
bash scripts/backup-argocd.sh initial-setup

# Test restore multiple times
bash scripts/stop-cluster-with-backup.sh test-run-1
bash scripts/start-cluster-with-restore.sh initial-setup

# Verify all configs restored correctly
kubectl -n argocd get applications
kubectl -n argocd get repositories
```

---

## 📝 Environment Variables

Load environment from `.env`:
```bash
source scripts/load-env.sh

# Now use variables
echo $ARGOCD_USERNAME
echo $ARGOCD_PASSWORD
echo $ARGOCD_SERVER
```

**Key variables:**
- `ARGOCD_USERNAME` - Admin username (default: admin)
- `ARGOCD_PASSWORD` - Admin password (auto-rotated on restore)
- `ARGOCD_SERVER` - Server address (default: localhost:8080)
- `ARGOCD_NAMESPACE` - Installation namespace (default: argocd)
- `ARGOCD_PORT` - Port for port-forward (default: 8080)

---

## 🛠️ Customization

### Cluster Configuration

Edit `kind/config/kind-cluster.yaml`:
```yaml
kind: Cluster
apiVersion: kind.x-k8s.io/v1alpha4
name: argocd-kind-cluster
nodes:
  - role: control-plane  # Master node
  - role: worker        # Worker node 1
  - role: worker        # Worker node 2
```

### ArgoCD Configuration

Edit `argocd/values/argocd-values.yaml`:
- Helm values for ArgoCD installation
- Ingress configuration
- Resource limits
- Authentication settings

---

## 📚 Additional Resources

- [ArgoCD Official Docs](https://argo-cd.readthedocs.io/)
- [Kind Documentation](https://kind.sigs.k8s.io/)
- [Kubernetes Documentation](https://kubernetes.io/docs/)
- [Helm Documentation](https://helm.sh/docs/)

---

## 📄 License

MIT License - See [LICENSE](LICENSE) file

---

## ✨ Key Features

- ✅ **One-command setup**: `bash scripts/cluster-start.sh`
- ✅ **Data persistence**: Automatic backup and restore
- ✅ **Security**: bcrypt password hashing, automatic rotation
- ✅ **Multiple backups**: Store and restore any backup point
- ✅ **Production-like**: 3-node cluster, proper RBAC, TLS
- ✅ **Local development**: No cloud costs, full control
- ✅ **GitOps ready**: Complete ArgoCD setup with examples

---

**Last Updated**: December 2025  
**Version**: 1.0
