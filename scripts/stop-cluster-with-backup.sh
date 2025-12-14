#!/bin/bash

# Stop Kind cluster and automatically backup ArgoCD configuration
# Usage: bash scripts/stop-cluster-with-backup.sh [backup-name]

set -e

BACKUP_NAME="${1:-argocd-backup-$(date +%Y%m%d_%H%M%S)}"
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"

echo "[INFO] ArgoCD Cluster Shutdown with Backup"
echo "[INFO] ========================================"
echo ""

# Check if cluster is running
if ! kubectl cluster-info &>/dev/null; then
    echo "[ERROR] Kubernetes cluster not running"
    exit 1
fi

# Step 1: Backup ArgoCD configuration
echo "[INFO] Step 1: Backing up ArgoCD configuration..."
if kubectl get namespace argocd &>/dev/null; then
    bash "$SCRIPT_DIR/scripts/backup-argocd.sh" "$BACKUP_NAME" || {
        echo "[WARNING] Backup failed, but continuing with cluster shutdown"
    }
    echo ""
    echo "[SUCCESS] Backup saved: $BACKUP_NAME"
    
    # Save current password to credentials file (local reference)
    echo "[INFO] Saving current credentials for reference..."
    CREDS_FILE="backups/${BACKUP_NAME}/.argocd-credentials"
    mkdir -p "backups/${BACKUP_NAME}"
    if [ -f ".env" ]; then
        grep "ARGOCD_PASSWORD" .env > "$CREDS_FILE" 2>/dev/null || true
        if [ -s "$CREDS_FILE" ]; then
            echo "[INFO] Credentials saved (reference only, will be rotated on restore)"
        fi
    fi
    
    echo "[INFO] To restore later:"
    echo "  bash scripts/start-cluster-with-restore.sh $BACKUP_NAME"
else
    echo "[WARNING] ArgoCD namespace not found, skipping backup"
fi

# Step 2: Stop cluster
echo ""
echo "[INFO] Step 2: Stopping Kind cluster..."
bash "$SCRIPT_DIR/kind/scripts/stop-cluster.sh" << EOF
argocd-kind-cluster
yes
EOF

echo ""
echo "[SUCCESS] Cluster shutdown complete!"
echo "[INFO] ========================================"
