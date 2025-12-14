#!/bin/bash

# Detect Host IP Address
# This script detects the local machine's IP address for use with nip.io

# Colors
BLUE='\033[0;34m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
RED='\033[0;31m'
NC='\033[0m'

log_info() { echo -e "${BLUE}[INFO]${NC} $1"; }
log_success() { echo -e "${GREEN}[SUCCESS]${NC} $1"; }
log_warning() { echo -e "${YELLOW}[WARNING]${NC} $1"; }
log_error() { echo -e "${RED}[ERROR]${NC} $1"; }

# Function to get primary IP
get_primary_ip() {
    case "$(uname -s)" in
        Darwin)
            # macOS
            # Try to get the primary network interface IP
            # First try en0 (wireless), then en1, then en2
            for interface in en0 en1 en2 eth0 wlan0; do
                ip=$(ifconfig "$interface" 2>/dev/null | grep "inet " | grep -v 127.0.0.1 | awk '{print $2}' | head -1)
                if [ -n "$ip" ]; then
                    echo "$ip"
                    return 0
                fi
            done
            
            # Fallback: use hostname -I (may not work on macOS)
            ip=$(hostname -I 2>/dev/null | awk '{print $1}')
            if [ -n "$ip" ] && [ "$ip" != "127.0.0.1" ]; then
                echo "$ip"
                return 0
            fi
            ;;
        Linux)
            # Linux - try multiple methods
            # Method 1: Use hostname -I
            ip=$(hostname -I 2>/dev/null | awk '{print $1}')
            if [ -n "$ip" ] && [ "$ip" != "127.0.0.1" ]; then
                echo "$ip"
                return 0
            fi
            
            # Method 2: Use ip command
            ip=$(ip route get 1 2>/dev/null | awk '{print $NF;exit}')
            if [ -n "$ip" ] && [ "$ip" != "127.0.0.1" ]; then
                echo "$ip"
                return 0
            fi
            
            # Method 3: Check common interfaces
            for interface in eth0 wlan0 ens0; do
                ip=$(ip addr show "$interface" 2>/dev/null | grep "inet " | grep -v 127.0.0.1 | awk '{print $2}' | cut -d'/' -f1 | head -1)
                if [ -n "$ip" ]; then
                    echo "$ip"
                    return 0
                fi
            done
            ;;
    esac
    
    return 1
}

# Function to validate IP
validate_ip() {
    local ip=$1
    local ip_regex="^([0-9]{1,3}\.){3}[0-9]{1,3}$"
    
    if [[ ! $ip =~ $ip_regex ]]; then
        return 1
    fi
    
    # Additional validation for IP octets
    for octet in $(echo "$ip" | tr '.' '\n'); do
        if [ "$octet" -gt 255 ]; then
            return 1
        fi
    done
    
    return 0
}

# Main logic
main() {
    log_info "Detecting host IP address..."
    
    # Try to get IP
    host_ip=$(get_primary_ip)
    
    if [ -z "$host_ip" ]; then
        log_error "Could not automatically detect IP address"
        log_info "Please specify your IP manually"
        exit 1
    fi
    
    # Validate IP
    if ! validate_ip "$host_ip"; then
        log_error "Invalid IP detected: $host_ip"
        exit 1
    fi
    
    # Check if it's localhost/loopback
    if [[ "$host_ip" == "127.0.0.1" ]] || [[ "$host_ip" == "localhost" ]]; then
        log_warning "Detected IP is localhost: $host_ip"
        log_info "This won't work for sharing. Please use your actual network IP."
        exit 1
    fi
    
    log_success "Host IP detected: $host_ip"
    echo "$host_ip"
}

# Run main
main "$@"
