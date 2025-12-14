#!/bin/bash

# Get the directory where this script is located
SCRIPT_DIR="$( cd "$( dirname "${BASH_SOURCE[0]}" )" && pwd )"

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

# Function to check if Kind is installed
check_kind_installed() {
    if ! command -v kind &> /dev/null; then
        log_error "Kind is not installed. Please install Kind first: https://kind.sigs.k8s.io/docs/user/quick-start/"
        exit 1
    fi
}

# Function to list available clusters
list_clusters() {
    kind get clusters 2>/dev/null || echo ""
}

# Function to delete Kind cluster
delete_cluster() {
    local cluster_name=$1
    
    log_info "Deleting Kind cluster: $cluster_name"
    
    if kind delete cluster --name "$cluster_name"; then
        log_success "Cluster '$cluster_name' deleted successfully!"
    else
        log_error "Failed to delete cluster '$cluster_name'"
        exit 1
    fi
}

# Main execution
main() {
    log_info "Kind Cluster Deletion Script"
    log_info "============================"
    
    # Check if Kind is installed
    check_kind_installed
    
    # List available clusters
    clusters=$(list_clusters)
    
    if [ -z "$clusters" ]; then
        log_warning "No Kind clusters found"
        exit 0
    fi
    
    log_info "Available clusters:"
    echo "$clusters" | nl
    
    printf "${BLUE}Enter cluster name to delete (or 'all' to delete all clusters): ${NC}" >&2
    read -r cluster_name
    
    if [ -z "$cluster_name" ]; then
        log_warning "No cluster name provided. Exiting."
        exit 0
    fi
    
    if [ "$cluster_name" = "all" ]; then
        log_warning "You are about to delete ALL Kind clusters!"
        printf "${RED}Are you sure? (yes/no): ${NC}" >&2
        read -r response
        
        if [[ "$response" =~ ^[Yy][Ee][Ss]$|^[Yy]$ ]]; then
            for cluster in $clusters; do
                delete_cluster "$cluster"
            done
            log_success "All clusters deleted"
        else
            log_info "Cancelled deletion"
            exit 0
        fi
    else
        # Check if cluster exists
        if echo "$clusters" | grep -q "^$(printf '%s\n' "$cluster_name" | sed 's/[[\.*^$/]/\\&/g')$"; then
            printf "${YELLOW}Are you sure you want to delete '%s'? (yes/no): ${NC}" "$cluster_name" >&2
            read -r response
            
            if [[ "$response" =~ ^[Yy][Ee][Ss]$|^[Yy]$ ]]; then
                delete_cluster "$cluster_name"
            else
                log_info "Cancelled deletion"
                exit 0
            fi
        else
            log_error "Cluster '$cluster_name' not found"
            exit 1
        fi
    fi
}

# Run main function
main "$@"
