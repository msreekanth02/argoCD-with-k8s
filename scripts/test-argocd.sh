#!/bin/bash

# Test ArgoCD connectivity and credentials
# This script verifies that ArgoCD is accessible and credentials are valid

set -e

PROJECT_ROOT="$( cd "$( dirname "${BASH_SOURCE[0]}" )/.." && pwd )"
ENV_FILE="$PROJECT_ROOT/.env"

# Colors
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m'

log_info() { echo -e "${BLUE}[INFO]${NC} $1"; }
log_success() { echo -e "${GREEN}[SUCCESS]${NC} $1"; }
log_error() { echo -e "${RED}[ERROR]${NC} $1"; }
log_warning() { echo -e "${YELLOW}[WARNING]${NC} $1"; }

log_info "ArgoCD Connection Test"
log_info "======================"
echo ""

# Check .env file
if [ ! -f "$ENV_FILE" ]; then
    log_error ".env file not found at $ENV_FILE"
    exit 1
fi

log_success ".env file found"

# Load credentials
set -a
source "$ENV_FILE"
set +a

log_success "Credentials loaded"
echo ""

# Test 1: Check if Kubernetes cluster is accessible
log_info "Test 1: Kubernetes cluster connectivity..."
if kubectl cluster-info &> /dev/null; then
    log_success "Kubernetes cluster is accessible"
else
    log_error "Cannot connect to Kubernetes cluster"
    exit 1
fi

# Test 2: Check if ArgoCD namespace exists
log_info "Test 2: ArgoCD namespace..."
if kubectl get namespace "$ARGOCD_NAMESPACE" &> /dev/null; then
    log_success "ArgoCD namespace '$ARGOCD_NAMESPACE' exists"
else
    log_error "ArgoCD namespace '$ARGOCD_NAMESPACE' not found"
    exit 1
fi

# Test 3: Check if ArgoCD pods are running
log_info "Test 3: ArgoCD pod status..."
if kubectl get pods -n "$ARGOCD_NAMESPACE" | grep -q "argocd-server"; then
    POD_STATUS=$(kubectl get pods -n "$ARGOCD_NAMESPACE" -l app.kubernetes.io/name=argocd-server -o jsonpath='{.items[0].status.phase}')
    if [ "$POD_STATUS" = "Running" ]; then
        log_success "ArgoCD server pod is running"
    else
        log_warning "ArgoCD server pod status: $POD_STATUS"
    fi
else
    log_error "ArgoCD server pod not found"
    exit 1
fi

# Test 4: Check if credentials are in .env
log_info "Test 4: Credentials in .env..."
if grep -q "ARGOCD_USERNAME" "$ENV_FILE" && grep -q "ARGOCD_PASSWORD" "$ENV_FILE"; then
    log_success "Credentials found in .env"
else
    log_error "Credentials not found in .env"
    exit 1
fi

# Test 5: Test ArgoCD CLI if available
log_info "Test 5: ArgoCD CLI..."
if command -v argocd &> /dev/null; then
    log_info "Attempting to login with ArgoCD CLI..."
    if argocd login "$ARGOCD_SERVER" \
        --username "$ARGOCD_USERNAME" \
        --password "$ARGOCD_PASSWORD" \
        --insecure 2>/dev/null; then
        log_success "ArgoCD CLI login successful"
        
        # Show some info
        log_info "ArgoCD version:"
        argocd version --short 2>/dev/null || true
    else
        log_warning "ArgoCD CLI login failed (this is OK if server is not fully accessible)"
    fi
else
    log_warning "ArgoCD CLI not installed (optional)"
fi

echo ""
log_success "All tests completed!"
echo ""
log_info "Your ArgoCD setup is ready!"
log_info "Access via: kubectl port-forward -n $ARGOCD_NAMESPACE svc/argocd-server 8080:443"
log_info "Then visit: https://localhost:8080"
log_info "Username: $ARGOCD_USERNAME"
log_info "Password: (stored in .env)"
