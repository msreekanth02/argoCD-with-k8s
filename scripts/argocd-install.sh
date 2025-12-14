#!/bin/bash

# ArgoCD Installation Script
# This script installs ArgoCD on a Kubernetes cluster using Helm
# ArgoCD runs in its own namespace to avoid interfering with your learning process

set -e

# Get the directory where this script is located
SCRIPT_DIR="$( cd "$( dirname "${BASH_SOURCE[0]}" )" && pwd )"
PROJECT_ROOT="$(dirname "$(dirname "$SCRIPT_DIR")")"
VALUES_DIR="$PROJECT_ROOT/argocd/values"

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

# Configuration
ARGOCD_NAMESPACE="argocd"
ARGOCD_REPO_NAME="argo"
ARGOCD_REPO_URL="https://argoproj.github.io/argo-helm"
ARGOCD_CHART="argo-cd"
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
        log_error "Helm is not installed. Please install Helm first: https://helm.sh/docs/intro/install/"
        exit 1
    fi
    log_success "Helm is installed"
}

# Function to check if kubectl is installed
check_kubectl_installed() {
    if ! command -v kubectl &> /dev/null; then
        log_error "kubectl is not installed. Please install kubectl first: https://kubernetes.io/docs/tasks/tools/"
        exit 1
    fi
    log_success "kubectl is installed"
}

# Function to check if cluster is accessible
check_cluster_connectivity() {
    if ! kubectl cluster-info &> /dev/null; then
        log_error "Cannot connect to Kubernetes cluster. Please ensure a cluster is running."
        exit 1
    fi
    log_success "Kubernetes cluster is accessible"
}

# Function to create namespace
create_namespace() {
    log_info "Creating namespace: $ARGOCD_NAMESPACE"
    
    if kubectl get namespace "$ARGOCD_NAMESPACE" &> /dev/null; then
        log_warning "Namespace '$ARGOCD_NAMESPACE' already exists"
    else
        kubectl create namespace "$ARGOCD_NAMESPACE"
        log_success "Namespace '$ARGOCD_NAMESPACE' created"
    fi
}

# Function to add Helm repository
add_helm_repo() {
    log_info "Adding ArgoCD Helm repository..."
    
    if helm repo list | grep -q "$ARGOCD_REPO_NAME"; then
        log_warning "Helm repository '$ARGOCD_REPO_NAME' already exists, updating..."
        helm repo update "$ARGOCD_REPO_NAME"
    else
        helm repo add "$ARGOCD_REPO_NAME" "$ARGOCD_REPO_URL"
        log_success "Helm repository added: $ARGOCD_REPO_NAME"
    fi
    
    # Update all helm repos
    helm repo update
    log_success "Helm repositories updated"
}

# Function to check if ArgoCD is already installed
argocd_installed() {
    kubectl get deployment -n "$ARGOCD_NAMESPACE" "$ARGOCD_RELEASE_NAME-server" &> /dev/null
}

# Function to install ArgoCD
install_argocd() {
    log_info "Installing ArgoCD..."
    
    if argocd_installed; then
        log_warning "ArgoCD is already installed in namespace '$ARGOCD_NAMESPACE'"
        printf "${YELLOW}Do you want to reinstall? (yes/no): ${NC}" >&2
        read -r response
        
        if [[ ! "$response" =~ ^[Yy][Ee][Ss]$|^[Yy]$ ]]; then
            log_info "Installation cancelled"
            return 0
        fi
        
        log_info "Uninstalling existing ArgoCD..."
        helm uninstall "$ARGOCD_RELEASE_NAME" -n "$ARGOCD_NAMESPACE" || true
        sleep 5
    fi
    
    # Check if custom values file exists
    local values_file="$VALUES_DIR/argocd-values.yaml"
    if [ ! -f "$values_file" ]; then
        log_warning "Custom values file not found at $values_file"
        log_info "Installing with default values..."
        helm install "$ARGOCD_RELEASE_NAME" "$ARGOCD_REPO_NAME/$ARGOCD_CHART" \
            -n "$ARGOCD_NAMESPACE" \
            --create-namespace
    else
        log_info "Installing with custom values from $values_file..."
        helm install "$ARGOCD_RELEASE_NAME" "$ARGOCD_REPO_NAME/$ARGOCD_CHART" \
            -n "$ARGOCD_NAMESPACE" \
            --values "$values_file" \
            --create-namespace
    fi
    
    log_success "ArgoCD installed successfully!"
}

# Function to wait for ArgoCD deployment
wait_for_argocd() {
    log_info "Waiting for ArgoCD deployments to be ready..."
    
    # Wait for server deployment
    kubectl rollout status deployment/"$ARGOCD_RELEASE_NAME-server" \
        -n "$ARGOCD_NAMESPACE" \
        --timeout=5m || true
    
    # Try alternate controller name
    if kubectl get deployment -n "$ARGOCD_NAMESPACE" "$ARGOCD_RELEASE_NAME-application-controller" &> /dev/null; then
        kubectl rollout status deployment/"$ARGOCD_RELEASE_NAME-application-controller" \
            -n "$ARGOCD_NAMESPACE" \
            --timeout=5m || true
    fi
    
    # Try repo server
    if kubectl get deployment -n "$ARGOCD_NAMESPACE" "$ARGOCD_RELEASE_NAME-repo-server" &> /dev/null; then
        kubectl rollout status deployment/"$ARGOCD_RELEASE_NAME-repo-server" \
            -n "$ARGOCD_NAMESPACE" \
            --timeout=5m || true
    fi
    
    log_success "ArgoCD deployments are ready!"
}

# Function to display ArgoCD access information
display_access_info() {
    log_info "========================================="
    log_info "ArgoCD Installation Complete!"
    log_info "========================================="
    
    # Get the service type and details
    local service_type=$(kubectl get service -n "$ARGOCD_NAMESPACE" "$ARGOCD_RELEASE_NAME-server" -o jsonpath='{.spec.type}')
    
    log_info "Namespace: $ARGOCD_NAMESPACE"
    log_info "Service Type: $service_type"
    
    if [ "$service_type" = "NodePort" ]; then
        local node_port=$(kubectl get service -n "$ARGOCD_NAMESPACE" "$ARGOCD_RELEASE_NAME-server" -o jsonpath='{.spec.ports[0].nodePort}')
        log_info "Access ArgoCD UI: https://localhost:$node_port"
        log_info "or use: kubectl port-forward -n $ARGOCD_NAMESPACE svc/$ARGOCD_RELEASE_NAME-server 8080:443"
    else
        log_info "To access ArgoCD, use port-forward:"
        log_info "kubectl port-forward -n $ARGOCD_NAMESPACE svc/$ARGOCD_RELEASE_NAME-server 8080:443"
    fi
    
    log_info ""
    log_info "Default Admin Password:"
    local admin_password=$(kubectl -n "$ARGOCD_NAMESPACE" get secret argocd-initial-admin-secret -o jsonpath="{.data.password}" | base64 -d)
    log_info "Username: admin"
    log_info "Password: $admin_password"
    
    log_info ""
    log_info "Useful commands:"
    log_info "  - Get admin password: kubectl -n $ARGOCD_NAMESPACE get secret argocd-initial-admin-secret -o jsonpath='{.data.password}' | base64 -d"
    log_info "  - View ArgoCD CLI: argocd login <server> --username admin --password <password>"
    log_info "  - Check status: kubectl get all -n $ARGOCD_NAMESPACE"
    log_info ""
    log_info "To uninstall ArgoCD, run: $SCRIPT_DIR/uninstall-argocd.sh"
    log_info "========================================="
}

# Main execution
main() {
    log_info "ArgoCD Installation Script"
    log_info "==========================="
    log_info "This will install ArgoCD in a separate namespace"
    log_info "to keep it isolated from your learning process"
    log_info ""
    
    # Pre-installation checks
    check_helm_installed
    check_kubectl_installed
    check_cluster_connectivity
    
    # Create namespace
    create_namespace
    
    # Add Helm repository
    add_helm_repo
    
    # Install ArgoCD
    install_argocd
    
    # Wait for deployment
    wait_for_argocd
    
    # Set permanent password if .env exists with ARGOCD_PASSWORD
    if [ -f "$(dirname "$0")/../../.env" ]; then
        source "$(dirname "$0")/../../.env"
        if [ -n "$ARGOCD_PASSWORD" ] && [ "$ARGOCD_PASSWORD" != "admin" ]; then
            log_info ""
            log_info "Setting permanent admin password from .env..."
            kubectl create secret generic argocd-initial-admin-secret \
              -n "$ARGOCD_NAMESPACE" \
              --from-literal=password="$ARGOCD_PASSWORD" \
              --dry-run=client -o yaml | kubectl apply -f - 2>/dev/null || true
            
            # Restart server to apply new password
            log_info "Restarting ArgoCD server to apply password..."
            kubectl rollout restart deployment/argocd-server -n "$ARGOCD_NAMESPACE" > /dev/null 2>&1
            
            # Wait for server to be ready again
            kubectl wait --for=condition=available --timeout=60s deployment/argocd-server -n "$ARGOCD_NAMESPACE" 2>/dev/null || true
            sleep 5
            
            log_success "Password from .env has been applied!"
        fi
    fi
    
    # Display access information
    display_access_info
}

# Run main function
main "$@"
