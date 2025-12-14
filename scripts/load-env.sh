#!/bin/bash

# Helper script to load ArgoCD credentials from .env file
# Source this script to load environment variables: source ./scripts/load-env.sh

PROJECT_ROOT="$( cd "$( dirname "${BASH_SOURCE[0]}" )/.." && pwd )"
ENV_FILE="$PROJECT_ROOT/.env"

if [ ! -f "$ENV_FILE" ]; then
    echo "❌ Error: .env file not found at $ENV_FILE"
    echo "Please run the install script first or create the .env file"
    return 1 2>/dev/null || exit 1
fi

# Source the .env file
set -a
source "$ENV_FILE"
set +a

echo "✓ Environment variables loaded from .env"
echo "  - ARGOCD_USERNAME: $ARGOCD_USERNAME"
echo "  - ARGOCD_SERVER: $ARGOCD_SERVER"
echo "  - ARGOCD_NAMESPACE: $ARGOCD_NAMESPACE"
