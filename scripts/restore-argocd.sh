#!/bin/bash

# ArgoCD Restore Script
# Restores ArgoCD applications, repositories, and configurations from a backup
# Usage: bash scripts/restore-argocd.sh [backup-name]

set -e

BACKUP_DIR="./backups"
BACKUP_NAME="${1:-}"

echo "[INFO] ArgoCD Restore Script"
echo "[INFO] ========================"
echo ""

# Check if backup name provided
if [ -z "${BACKUP_NAME}" ]; then
    echo "[ERROR] No backup name provided!"
    echo ""
    echo "Available backups:"
    if [ -d "${BACKUP_DIR}" ]; then
        ls -1 "${BACKUP_DIR}" | sed 's/^/  - /'
    else
        echo "  No backups found in ${BACKUP_DIR}"
    fi
    echo ""
    echo "Usage: bash scripts/restore-argocd.sh <backup-name>"
    exit 1
fi

BACKUP_PATH="${BACKUP_DIR}/${BACKUP_NAME}"

# Check if backup exists
if [ ! -d "${BACKUP_PATH}" ]; then
    echo "[ERROR] Backup not found: ${BACKUP_PATH}"
    echo ""
    echo "Available backups:"
    ls -1 "${BACKUP_DIR}" | sed 's/^/  - /'
    exit 1
fi

# Check if ArgoCD is running
if ! kubectl get namespace argocd &>/dev/null; then
    echo "[ERROR] ArgoCD namespace not found. Install ArgoCD first:"
    echo "  bash argocd/scripts/install-argocd.sh"
    exit 1
fi

# Wait for ArgoCD to be ready
echo "[INFO] Waiting for ArgoCD to be ready..."
kubectl wait --for=condition=available --timeout=300s deployment/argocd-server -n argocd 2>/dev/null || true

echo "[INFO] Restoring from backup: ${BACKUP_NAME}"
echo ""

# Restore namespaces
if [ -f "${BACKUP_PATH}/namespaces.yaml" ]; then
    echo "[INFO] Restoring namespaces..."
    kubectl apply -f "${BACKUP_PATH}/namespaces.yaml" >/dev/null 2>&1 || true
fi

# Restore all secrets (includes repository secrets, argocd-secret, etc.)
if [ -f "${BACKUP_PATH}/secrets-all.yaml" ]; then
    echo "[INFO] Restoring all ArgoCD secrets (credentials, repositories, etc.)..."
    kubectl apply -f "${BACKUP_PATH}/secrets-all.yaml" >/dev/null 2>&1 || echo "[WARNING] Failed to restore all secrets"
fi

# Rotate admin password for security
echo "[INFO] Rotating admin password..."
RESTORE_PASSWORD=$(openssl rand -base64 12 | tr -d '=+/' | cut -c1-16)

# Function to generate bcrypt hash
generate_bcrypt_hash() {
    local password=$1
    htpasswd -bnBC 10 admin "$password" | cut -d: -f2
}

# Generate bcrypt hash
BCRYPT_HASH=$(generate_bcrypt_hash "$RESTORE_PASSWORD")
ENCODED_HASH=$(echo -n "$BCRYPT_HASH" | base64)

# Update the secret with new password
kubectl -n argocd patch secret argocd-secret \
    --type json \
    -p "[{\"op\":\"replace\",\"path\":\"/data/admin.password\",\"value\":\"$ENCODED_HASH\"}]" \
    >/dev/null 2>&1 || echo "[WARNING] Failed to update admin password"

# Restart server to apply password change
kubectl -n argocd rollout restart deployment/argocd-server >/dev/null 2>&1
echo "[INFO] Server restarted with new credentials"

# Restore projects
if [ -f "${BACKUP_PATH}/projects.yaml" ]; then
    echo "[INFO] Restoring ArgoCD projects..."
    kubectl apply -f "${BACKUP_PATH}/projects.yaml" >/dev/null 2>&1 || echo "[WARNING] Failed to restore projects"
fi

# Restore repositories
if [ -f "${BACKUP_PATH}/repositories.yaml" ]; then
    echo "[INFO] Restoring ArgoCD repositories..."
    kubectl apply -f "${BACKUP_PATH}/repositories.yaml" >/dev/null 2>&1 || echo "[WARNING] Failed to restore repositories"
fi

# Restore applications
if [ -f "${BACKUP_PATH}/applications.yaml" ]; then
    echo "[INFO] Restoring ArgoCD applications..."
    kubectl apply -f "${BACKUP_PATH}/applications.yaml" >/dev/null 2>&1 || echo "[WARNING] Failed to restore applications"
fi

echo ""
echo "[SUCCESS] Restore completed!"
echo "[INFO] Backup restored from: ${BACKUP_PATH}"
echo ""
echo "[CREDENTIALS] Updated ArgoCD Admin Credentials:"
echo "  Username: admin"
echo "  Password: $RESTORE_PASSWORD"
echo ""
echo "[INFO] Next steps:"
echo "  1. Update .env file with new password:"
echo "     ARGOCD_PASSWORD=$RESTORE_PASSWORD"
echo ""
echo "  2. Check restoration status:"
echo "     kubectl get applications -n argocd"
echo "     kubectl get repositories -n argocd"
echo ""
echo "  3. Start port-forward to access ArgoCD:"
echo "     kubectl port-forward -n argocd svc/argocd-server 8080:443 &"
echo ""
echo "  4. Open browser: https://localhost:8080"
