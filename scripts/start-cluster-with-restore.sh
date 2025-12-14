#!/bin/bash

# Start Kind cluster and automatically restore ArgoCD backup
# Usage: bash scripts/start-cluster-with-restore.sh [backup-name]

set -e

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"

# Auto-detect latest backup if not specified
if [ -z "$1" ]; then
    BACKUP_NAME=$(ls -1td "$SCRIPT_DIR/backups"/argocd-backup-* 2>/dev/null | head -1 | xargs basename)
    if [ -z "$BACKUP_NAME" ]; then
        BACKUP_NAME="initial-setup"
    fi
else
    BACKUP_NAME="$1"
fi

echo "[INFO] ArgoCD Cluster Startup with Restore"
echo "[INFO] ======================================="
echo "[INFO] Using backup: $BACKUP_NAME"
echo ""

# Step 1: Start cluster
echo "[INFO] Step 1: Starting Kind cluster..."
bash "$SCRIPT_DIR/kind/scripts/start-cluster.sh" << EOF

EOF

echo ""
echo "[INFO] Waiting for all nodes to be ready..."
kubectl wait --for=condition=Ready node --all --timeout=120s 2>/dev/null

# Step 2: Install ArgoCD
echo ""
echo "[INFO] Step 2: Installing ArgoCD..."
bash "$SCRIPT_DIR/argocd/scripts/install-argocd.sh" > /tmp/argocd-install.log 2>&1

# Extract and save new password (in case backup doesn't have one)
NEW_PASS=$(kubectl -n argocd get secret argocd-initial-admin-secret -o jsonpath="{.data.password}" | base64 -d | tr -d '\n')
sed -i '' "s/ARGOCD_PASSWORD=.*/ARGOCD_PASSWORD=$NEW_PASS/" "$SCRIPT_DIR/.env"

echo ""
echo "[INFO] Step 3: Checking for backup to restore..."
if [ -d "$SCRIPT_DIR/backups/$BACKUP_NAME" ]; then
    echo "[INFO] Found backup: $BACKUP_NAME"
    echo "[INFO] Restoring ArgoCD configuration..."
    bash "$SCRIPT_DIR/scripts/restore-argocd.sh" "$BACKUP_NAME" > /tmp/argocd-restore.log 2>&1
    echo "[SUCCESS] Backup restored!"
else
    echo "[WARNING] Backup not found: $BACKUP_NAME"
    echo "[INFO] Available backups:"
    if [ -d "$SCRIPT_DIR/backups" ]; then
        ls -1 "$SCRIPT_DIR/backups" | sed 's/^/  - /'
    else
        echo "  No backups directory found"
    fi
fi

echo ""
echo "[INFO] Step 4: Starting port-forward..."
pkill -f "kubectl port-forward.*argocd-server" 2>/dev/null || true
sleep 1
kubectl port-forward -n argocd svc/argocd-server 8080:80 &

echo ""
echo "[SUCCESS] Cluster startup complete!"
echo "[INFO] ======================================="
echo ""
echo "Access ArgoCD:"
echo "  URL: https://localhost:8080"
echo "  Username: admin"
echo "  Password: $(grep ARGOCD_PASSWORD "$SCRIPT_DIR/.env" | cut -d= -f2)"
echo ""
echo "Stop cluster with:"
echo "  bash kind/scripts/stop-cluster.sh"
