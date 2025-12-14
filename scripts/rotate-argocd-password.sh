#!/bin/bash
# Script to rotate ArgoCD admin password
# Generates a new random password and updates the secret
# Usage: ./rotate-argocd-password.sh [password]
# If no password provided, generates a random one

set -e

# Color output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m' # No Color

# Configuration
NAMESPACE="argocd"
SECRET_NAME="argocd-secret"
PASSWORD_LENGTH=16

# Function to generate random password
generate_password() {
    # Generate a random password using base64 from /dev/urandom
    # Remove special characters that might cause issues
    openssl rand -base64 12 | tr -d '=+/' | cut -c1-$PASSWORD_LENGTH
}

# Function to generate bcrypt hash
generate_bcrypt_hash() {
    local password=$1
    # Use htpasswd to generate bcrypt hash
    htpasswd -bnBC 10 admin "$password" | cut -d: -f2
}

# Check if kubectl is available
if ! command -v kubectl &> /dev/null; then
    echo -e "${RED}❌ kubectl not found. Please install kubectl.${NC}"
    exit 1
fi

# Check if htpasswd is available
if ! command -v htpasswd &> /dev/null; then
    echo -e "${RED}❌ htpasswd not found. Please install apache2-utils (or httpd on macOS).${NC}"
    exit 1
fi

# Determine password
if [ -z "$1" ]; then
    # Generate random password
    PASSWORD=$(generate_password)
    echo -e "${YELLOW}ℹ️  Generating random password...${NC}"
else
    # Use provided password
    PASSWORD="$1"
fi

echo -e "${YELLOW}🔄 Rotating ArgoCD admin password...${NC}"
echo -e "${YELLOW}   Password: $PASSWORD${NC}"

# Generate bcrypt hash
echo -e "${YELLOW}📝 Generating bcrypt hash...${NC}"
BCRYPT_HASH=$(generate_bcrypt_hash "$PASSWORD")

# Base64 encode the hash (required for Kubernetes secrets)
ENCODED_HASH=$(echo -n "$BCRYPT_HASH" | base64)

# Check if secret exists
if ! kubectl -n "$NAMESPACE" get secret "$SECRET_NAME" &> /dev/null; then
    echo -e "${RED}❌ Secret $SECRET_NAME not found in namespace $NAMESPACE${NC}"
    exit 1
fi

# Patch the secret with new password hash
echo -e "${YELLOW}🔐 Updating Kubernetes secret...${NC}"
kubectl -n "$NAMESPACE" patch secret "$SECRET_NAME" \
    --type json \
    -p "[{\"op\":\"replace\",\"path\":\"/data/admin.password\",\"value\":\"$ENCODED_HASH\"}]"

echo -e "${GREEN}✅ Secret patched successfully${NC}"

# Restart argocd-server to apply changes
echo -e "${YELLOW}🔄 Restarting argocd-server...${NC}"
kubectl -n "$NAMESPACE" rollout restart deployment/argocd-server

# Wait for rollout
echo -e "${YELLOW}⏳ Waiting for server to be ready...${NC}"
kubectl -n "$NAMESPACE" rollout status deployment/argocd-server --timeout=120s

echo -e "${GREEN}✅ Password rotation complete!${NC}"
echo ""
echo -e "${GREEN}Updated credentials:${NC}"
echo "  Username: admin"
echo "  Password: $PASSWORD"
echo ""
echo -e "${YELLOW}💾 Update your .env file with:${NC}"
echo "  ARGOCD_PASSWORD=$PASSWORD"
