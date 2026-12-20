```bash
#!/bin/bash
set -euo pipefail

# --------------------------------------------------
# Configuration
# --------------------------------------------------

REMOTE="sky"
REMOTE_NGINX="/etc/nginx"

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
LOCAL_NGINX="$SCRIPT_DIR"

# AWS SSM Parameter Store
SSM_CERT="/nginx/ssl/cert"
SSM_KEY="/nginx/ssl/private-key"

# Remote SSL certificate paths
REMOTE_SSL_DIR="$REMOTE_NGINX/ssl"
REMOTE_CERT="$REMOTE_SSL_DIR/codex-live-pub-cert.pem"
REMOTE_KEY="$REMOTE_SSL_DIR/codex-live-pri-cert.pem"

echo "=========================================="
echo " Starting Nginx Deployment"
echo " Remote: $REMOTE"
echo "=========================================="

# --------------------------------------------------
# 1. Synchronize Nginx configuration
# --------------------------------------------------

echo ""
echo "[1/5] Syncing Nginx configuration to $REMOTE..."

rsync -av --delete \
    --exclude='.git/' \
    --exclude='.DS_Store' \
    --exclude='.gitignore' \
    --exclude='deploy.sh' \
    --exclude='ssl/' \
    "$LOCAL_NGINX/" \
    "$REMOTE:$REMOTE_NGINX/" \
    --rsync-path="sudo rsync"

echo "Nginx configuration synchronized."

# --------------------------------------------------
# 2. Retrieve SSL certificate and private key
# --------------------------------------------------

echo ""
echo "[2/5] Retrieving SSL certificates from AWS SSM..."

ssh "$REMOTE" "sudo mkdir -p '$REMOTE_SSL_DIR'"

# Retrieve certificate
ssh "$REMOTE" \
    "aws ssm get-parameter \
    --name '$SSM_CERT' \
    --with-decryption \
    --query 'Parameter.Value' \
    --output text | sudo tee '$REMOTE_CERT' > /dev/null"

# Retrieve private key
ssh "$REMOTE" \
    "aws ssm get-parameter \
    --name '$SSM_KEY' \
    --with-decryption \
    --query 'Parameter.Value' \
    --output text | sudo tee '$REMOTE_KEY' > /dev/null"

# Set restrictive permissions
ssh "$REMOTE" \
    "sudo chmod 644 '$REMOTE_CERT' && \
     sudo chmod 600 '$REMOTE_KEY'"

echo "SSL certificates retrieved successfully."

# --------------------------------------------------
# 3. Validate Nginx configuration
# --------------------------------------------------

echo ""
echo "[3/5] Testing Nginx configuration..."

ssh "$REMOTE" "sudo nginx -t"

echo "Nginx configuration is valid."

# --------------------------------------------------
# 4. Reload Nginx
# --------------------------------------------------

echo ""
echo "[4/5] Reloading Nginx..."

ssh "$REMOTE" "sudo systemctl reload nginx"

echo "Nginx reloaded successfully."

# --------------------------------------------------
# 5. Verify Nginx service
# --------------------------------------------------

echo ""
echo "[5/5] Checking Nginx service status..."

ssh "$REMOTE" "sudo systemctl is-active nginx"

echo ""
echo "=========================================="
echo " Nginx Deployment Completed Successfully"
echo "=========================================="
```