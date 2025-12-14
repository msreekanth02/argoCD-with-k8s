#!/bin/bash

# ArgoCD Uninstallation Script
# This script safely removes ArgoCD from the Kubernetes cluster

set -e

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

# Configuration
ARGOCD_NAMESPACE="argocd"
ARGOCD_RELEASE_NAME="argocd"

# Function to print colored output
log_info() {
    echo -e "${BLUE}[INFO]${NC} $1"
}

log_success() {
    echo -e "${GREEN}[SUCCESS]${NC} $1"
}

log_warning() {
    echo -e "${YELLOW}[WARNING]${NC} $1"
}

log_error() {
    echo -e "${RED}[ERROR]${NC} $1"
}

# Function to check if Helm is installed
check_helm_installed() {
    if ! command -v helm &> /dev/null; then
        log_error "Helm is not installed"
        exit 1
    fi
}

# Function to check if kubectl is installed
check_kubectl_installed() {
    if ! command -v kubectl &> /dev/null; then
        log_error "kubectl is not installed"
        exit 1
    fi
}

# Function to check if cluster is accessible
check_cluster_connectivity() {
    if ! kubectl cluster-info &> /dev/null; then
        log_error "Cannot connect to Kubernetes cluster"
        exit 1
    fi
}

# Function to check if ArgoCD is installed
argocd_installed() {
    kubectl get namespace "$ARGOCD_NAMESPACE" &> /dev/null
}

# Function to uninstall ArgoCD
uninstall_argocd() {
    log_warning "You are about to uninstall ArgoCD from namespace '$ARGOCD_NAMESPACE'"
    printf "${RED}This action cannot be undone. Continue? (yes/no): ${NC}" >&2
    read -r response
    
    if [[ ! "$response" =~ ^[Yy][Ee][Ss]$|^[Yy]$ ]]; then
        log_info "Uninstallation cancelled"
        exit 0
    fi
    
    log_info "Uninstalling ArgoCD Helm release..."
    
    if helm list -n "$ARGOCD_NAMESPACE" 2>/dev/null | grep -q "$ARGOCD_RELEASE_NAME"; then
        helm uninstall "$ARGOCD_RELEASE_NAME" -n "$ARGOCD_NAMESPACE"
        log_success "Helm release '$ARGOCD_RELEASE_NAME' uninstalled"
    else
        log_warning "Helm release '$ARGOCD_RELEASE_NAME' not found"
    fi
    
    log_info "Waiting for resources to be deleted..."
    sleep 10
    
    # Delete namespace
    printf "${YELLOW}Delete the '$ARGOCD_NAMESPACE' namespace as well? (yes/no): ${NC}" >&2
    read -r response
    
    if [[ "$response" =~ ^[Yy][Ee][Ss]$|^[Yy]$ ]]; then
        log_info "Deleting namespace '$ARGOCD_NAMESPACE'..."
        kubectl delete namespace "$ARGOCD_NAMESPACE"
        log_success "Namespace '$ARGOCD_NAMESPACE' deleted"
    else
        log_info "Namespace '$ARGOCD_NAMESPACE' kept"
    fi
    
    log_success "ArgoCD uninstallation complete!"
}

# Main execution
main() {
    log_info "ArgoCD Uninstallation Script"
    log_info "============================"
    log_info ""
    
    # Pre-uninstallation checks
    check_helm_installed
    check_kubectl_installed
    check_cluster_connectivity
    
    # Check if ArgoCD namespace exists
    if ! argocd_installed; then
        log_warning "ArgoCD namespace '$ARGOCD_NAMESPACE' not found"
        log_info "Nothing to uninstall"
        exit 0
    fi
    
    # Uninstall ArgoCD
    uninstall_argocd
}

# Run main function
main "$@"
