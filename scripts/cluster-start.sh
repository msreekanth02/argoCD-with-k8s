#!/bin/bash

# Get the directory where this script is located
SCRIPT_DIR="$( cd "$( dirname "${BASH_SOURCE[0]}" )" && pwd )"
PROJECT_ROOT="$(dirname "$(dirname "$SCRIPT_DIR")")"
CONFIG_DIR="$PROJECT_ROOT/kind/config"

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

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

# Function to prompt user for cluster name
get_cluster_name() {
    local default_name="argocd-kind-cluster"
    printf "${BLUE}Enter cluster name (default: %s): ${NC}" "$default_name" >&2
    read -r cluster_name
    cluster_name="${cluster_name:-$default_name}"
    echo "$cluster_name"
}

# Function to check if Kind is installed
check_kind_installed() {
    if ! command -v kind &> /dev/null; then
        log_error "Kind is not installed. Please install Kind first: https://kind.sigs.k8s.io/docs/user/quick-start/"
        exit 1
    fi
    log_success "Kind is installed"
}

# Function to check if Docker is running
check_docker_running() {
    if ! docker info &> /dev/null; then
        log_error "Docker is not running. Please start Docker and try again."
        log_info "On macOS, you can start Docker by running: open -a Docker"
        exit 1
    fi
    log_success "Docker is running"
}

# Function to check network connectivity
check_network_connectivity() {
    log_info "Checking network connectivity..."
    if ! ping -c 1 docker.io &> /dev/null; then
        log_warning "Unable to reach docker.io. Please ensure you have internet connectivity."
        log_info "Kind will attempt to create the cluster but may fail if images cannot be pulled."
    else
        log_success "Network connectivity verified"
    fi
}

# Function to check if cluster exists
cluster_exists() {
    local cluster_name=$1
    kind get clusters 2>/dev/null | grep -q "^$(printf '%s\n' "$cluster_name" | sed 's/[[\.*^$/]/\\&/g')$"
}

# Function to create Kind cluster
create_cluster() {
    local cluster_name=$1
    
    log_info "Creating Kind cluster: $cluster_name"
    log_info "Configuration: 1 control-plane node, 2 worker nodes"
    log_info "Kubernetes version: v1.27.0"
    
    # Create a temporary config file with the cluster name substituted
    local temp_config="/tmp/kind-${cluster_name}-config.yaml"
    sed "s|\${CLUSTER_NAME}|${cluster_name}|g" "$CONFIG_DIR/kind-cluster.yaml" > "$temp_config"
    
    # Validate config file exists
    if [ ! -f "$temp_config" ]; then
        log_error "Failed to create temporary config file"
        exit 1
    fi
    
    # Create the cluster
    if kind create cluster --config "$temp_config" 2>&1; then
        log_success "Cluster '$cluster_name' created successfully!"
        log_info "Cluster nodes:"
        kubectl get nodes --no-headers || true
        log_info "You can interact with the cluster using: kubectl"
        log_success "To delete the cluster, run: $SCRIPT_DIR/stop-cluster.sh"
        
        # Cleanup temp config
        rm -f "$temp_config"
    else
        log_error "Failed to create cluster"
        log_error "Troubleshooting tips:"
        log_error "1. Ensure you have internet connectivity to pull Docker images"
        log_error "2. Check Docker is running: docker info"
        log_error "3. Check Docker disk space: docker system df"
        log_error "4. Try pulling the image manually: docker pull kindest/node:v1.27.0"
        log_error "5. For more help, visit: https://kind.sigs.k8s.io/docs/user/troubleshooting/"
        rm -f "$temp_config"
        exit 1
    fi
}

# Main execution
main() {
    log_info "Kind Cluster Creation Script"
    log_info "============================"
    
    # Check if Kind is installed
    check_kind_installed
    
    # Check if Docker is running
    check_docker_running
    
    # Check network connectivity
    check_network_connectivity
    
    # Get cluster name from user
    cluster_name=$(get_cluster_name)
    
    log_info "Using cluster name: $cluster_name"
    
    # Check if cluster already exists
    if cluster_exists "$cluster_name"; then
        log_warning "Cluster '$cluster_name' already exists!"
        printf "${YELLOW}Do you want to continue with the existing cluster? (yes/no): ${NC}" >&2
        read -r response
        
        if [[ "$response" =~ ^[Yy][Ee][Ss]$|^[Yy]$ ]]; then
            log_info "Connecting to existing cluster: $cluster_name"
            kubectl cluster-info --context "kind-${cluster_name}" || true
            log_success "You are now connected to cluster '$cluster_name'"
        else
            log_info "Exiting without creating or modifying cluster"
            exit 0
        fi
    else
        create_cluster "$cluster_name"
    fi
}

# Run main function
main "$@"
