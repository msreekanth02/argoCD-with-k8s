#!/bin/bash

# ArgoCD Backup Script
# Backs up all ArgoCD applications, repositories, and configurations
# Usage: bash scripts/backup-argocd.sh [backup-name]

set -e

BACKUP_DIR="./backups"
TIMESTAMP=$(date +%Y%m%d_%H%M%S)
BACKUP_NAME="${1:-argocd-backup-${TIMESTAMP}}"
BACKUP_PATH="${BACKUP_DIR}/${BACKUP_NAME}"

echo "[INFO] ArgoCD Backup Script"
echo "[INFO] ======================"
echo ""

# Check if ArgoCD is running
if ! kubectl get namespace argocd &>/dev/null; then
    echo "[ERROR] ArgoCD namespace not found. Is ArgoCD installed?"
    exit 1
fi

# Create backup directory
mkdir -p "${BACKUP_PATH}"
echo "[INFO] Creating backup directory: ${BACKUP_PATH}"

# Backup ArgoCD applications
echo "[INFO] Backing up ArgoCD applications..."
kubectl get applications -n argocd -o yaml > "${BACKUP_PATH}/applications.yaml" || echo "[WARNING] No applications found"

# Backup ArgoCD repositories
echo "[INFO] Backing up ArgoCD repositories..."
kubectl get repositories -n argocd -o yaml > "${BACKUP_PATH}/repositories.yaml" || echo "[WARNING] No repositories found"

# Backup ArgoCD project definitions
echo "[INFO] Backing up ArgoCD projects..."
kubectl get appprojects -n argocd -o yaml > "${BACKUP_PATH}/projects.yaml" || echo "[WARNING] No projects found"

# Backup ArgoCD server configuration
echo "[INFO] Backing up ArgoCD server configuration..."
kubectl get configmap argocd-cmd-params-cm -n argocd -o yaml > "${BACKUP_PATH}/config-cmd-params.yaml" 2>/dev/null || echo "[WARNING] Config not found"
kubectl get configmap argocd-rbac-cm -n argocd -o yaml > "${BACKUP_PATH}/config-rbac.yaml" 2>/dev/null || echo "[WARNING] RBAC config not found"

# Backup ALL secrets from argocd namespace (includes argocd-secret and repository secrets)
echo "[INFO] Backing up all ArgoCD secrets (credentials, repositories, etc.)..."
kubectl get secrets -n argocd -o yaml > "${BACKUP_PATH}/secrets-all.yaml" 2>/dev/null || echo "[WARNING] Secrets not backed up"

# Also backup just argocd-secret for reference
kubectl get secret argocd-secret -n argocd -o yaml > "${BACKUP_PATH}/secret.yaml" 2>/dev/null || echo "[WARNING] Main secret not backed up (sensitive data)"

# Backup custom namespace data if needed
echo "[INFO] Backing up all namespaces..."
kubectl get ns -o yaml > "${BACKUP_PATH}/namespaces.yaml"

# Create metadata file
cat > "${BACKUP_PATH}/BACKUP_INFO.txt" << EOF
ArgoCD Backup Information
=========================
Backup Date: $(date)
Backup Name: ${BACKUP_NAME}
Cluster Name: $(kubectl config current-context)
Kubernetes Version: $(kubectl version --short 2>/dev/null | grep Server | cut -d' ' -f2)

Files Included:
- applications.yaml: All ArgoCD Applications
- repositories.yaml: All Git repositories configured in ArgoCD
- projects.yaml: All ArgoCD AppProject definitions
- config-cmd-params.yaml: ArgoCD server parameters
- config-rbac.yaml: ArgoCD RBAC configuration
- secret.yaml: ArgoCD secrets (handle with care!)
- namespaces.yaml: All Kubernetes namespaces

Restore Instructions:
=====================
1. Start your cluster: bash kind/scripts/start-cluster.sh
2. Install ArgoCD: bash argocd/scripts/install-argocd.sh
3. Restore backup: bash scripts/restore-argocd.sh ${BACKUP_NAME}

EOF

echo ""
echo "[SUCCESS] Backup completed!"
echo "[INFO] Backup location: ${BACKUP_PATH}"
echo "[INFO] Files created:"
ls -lh "${BACKUP_PATH}" | tail -n +2 | awk '{print "  - " $9 " (" $5 ")"}'
echo ""
echo "[INFO] To restore this backup after restarting the cluster, run:"
echo "  bash scripts/restore-argocd.sh ${BACKUP_NAME}"
