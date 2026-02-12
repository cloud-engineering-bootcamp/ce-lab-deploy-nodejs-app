#!/bin/bash
# =============================================================================
# deploy.sh - Production Deployment Script for Node.js Express App
# Lab: ce-lab-deploy-nodejs | Week 2 Deployment Lab
# =============================================================================

set -e  # Exit immediately if any command fails

# ── Colors for output ────────────────────────────────────────────────────────
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

# ── Helper functions ─────────────────────────────────────────────────────────
log()     { echo -e "${BLUE}[INFO]${NC}  $1"; }
success() { echo -e "${GREEN}[OK]${NC}    $1"; }
warn()    { echo -e "${YELLOW}[WARN]${NC}  $1"; }
error()   { echo -e "${RED}[ERROR]${NC} $1"; exit 1; }
section() { echo -e "\n${BLUE}════════════════════════════════════${NC}"; \
            echo -e "${BLUE}  $1${NC}"; \
            echo -e "${BLUE}════════════════════════════════════${NC}"; }

# ── Configuration ─────────────────────────────────────────────────────────────
APP_DIR="$HOME/app"
APP_PORT=8080
REPO_URL="${REPO_URL:-}"  # Set via env var or pass as arg
NODE_VERSION="18"

# =============================================================================
section "STEP 1: System Update"
# =============================================================================
log "Updating system packages..."
sudo yum update -y -q
success "System packages updated"

# =============================================================================
section "STEP 2: Install Node.js ${NODE_VERSION}"
# =============================================================================
if command -v node &> /dev/null; then
  CURRENT_VERSION=$(node --version)
  success "Node.js already installed: $CURRENT_VERSION"
else
  log "Installing Node.js ${NODE_VERSION}.x..."
  curl -sL https://rpm.nodesource.com/setup_${NODE_VERSION}.x | sudo bash - > /dev/null 2>&1
  sudo yum install -y nodejs > /dev/null 2>&1
  success "Node.js installed: $(node --version)"
  success "npm installed: $(npm --version)"
fi

# =============================================================================
section "STEP 3: Install PM2 Process Manager"
# =============================================================================
if command -v pm2 &> /dev/null; then
  success "PM2 already installed: $(pm2 --version)"
else
  log "Installing PM2 globally..."
  sudo npm install -g pm2 > /dev/null 2>&1
  success "PM2 installed: $(pm2 --version)"
fi

# =============================================================================
section "STEP 4: Deploy Application"
# =============================================================================
log "Setting up application directory: $APP_DIR"
mkdir -p "$APP_DIR"
cd "$APP_DIR"

# Clone from git or copy files
if [ -n "$REPO_URL" ]; then
  log "Cloning from: $REPO_URL"
  git clone "$REPO_URL" . 2>/dev/null || git pull
  success "Code pulled from repository"
else
  warn "No REPO_URL set - creating app files manually"

  # Create app.js
  cat > app.js <<'APPEOF'
const express = require('express');
const app = express();
const port = process.env.PORT || 8080;

app.use(express.json());

app.use((req, res, next) => {
  console.log(`[${new Date().toISOString()}] ${req.method} ${req.path}`);
  next();
});

app.get('/', (req, res) => {
  res.json({
    message: 'Week 2 Deployment Lab',
    hostname: process.env.HOSTNAME,
    uptime: process.uptime(),
    environment: process.env.NODE_ENV || 'development',
    timestamp: new Date().toISOString()
  });
});

app.get('/health', (req, res) => {
  res.status(200).json({
    status: 'healthy',
    timestamp: new Date().toISOString(),
    uptime: process.uptime()
  });
});

app.listen(port, () => {
  console.log(`Server running on port ${port}`);
  console.log(`Environment: ${process.env.NODE_ENV || 'development'}`);
});
APPEOF

  # Create package.json
  cat > package.json <<'PKGEOF'
{
  "name": "ce-lab-deploy-nodejs",
  "version": "1.0.0",
  "description": "Week 2 Deployment Lab",
  "main": "app.js",
  "scripts": {
    "start": "node app.js"
  },
  "dependencies": {
    "express": "^4.18.2"
  }
}
PKGEOF
fi

# Install dependencies
log "Installing npm dependencies..."
npm install --production > /dev/null 2>&1
success "Dependencies installed"

# Set up environment file
if [ ! -f .env ]; then
  log "Creating .env file..."
  PUBLIC_IP=$(curl -s http://169.254.169.254/latest/meta-data/public-ipv4 2>/dev/null || echo "localhost")
  cat > .env <<ENVEOF
PORT=${APP_PORT}
NODE_ENV=production
APP_VERSION=1.0.0
HOSTNAME=$(hostname)
ENVEOF
  success ".env file created"
fi

# =============================================================================
section "STEP 5: Configure PM2"
# =============================================================================
log "Stopping existing PM2 processes (if any)..."
pm2 delete myapp 2>/dev/null || true

log "Starting application with PM2..."
if [ -f pm2/ecosystem.config.js ]; then
  pm2 start pm2/ecosystem.config.js --env production
else
  pm2 start app.js \
    --name myapp \
    --env production \
    -- NODE_ENV=production
fi

log "Saving PM2 process list..."
pm2 save
success "PM2 process saved"

log "Setting up PM2 startup script..."
PM2_STARTUP=$(pm2 startup | grep "sudo" | tail -1)
if [ -n "$PM2_STARTUP" ]; then
  eval "$PM2_STARTUP"
  success "PM2 startup configured - app will restart on reboot"
else
  warn "Could not auto-configure PM2 startup - run 'pm2 startup' manually"
fi

# =============================================================================
section "STEP 6: Install & Configure Nginx"
# =============================================================================
if ! command -v nginx &> /dev/null; then
  log "Installing Nginx..."
  sudo yum install -y nginx > /dev/null 2>&1
  success "Nginx installed"
fi

log "Writing Nginx configuration..."
sudo tee /etc/nginx/conf.d/app.conf > /dev/null <<NGINXEOF
server {
    listen 80;
    server_name _;

    access_log /var/log/nginx/app_access.log;
    error_log  /var/log/nginx/app_error.log;

    add_header X-Frame-Options "SAMEORIGIN";
    add_header X-Content-Type-Options "nosniff";

    location / {
        proxy_pass         http://localhost:${APP_PORT};
        proxy_http_version 1.1;
        proxy_set_header Upgrade    \$http_upgrade;
        proxy_set_header Connection 'upgrade';
        proxy_set_header Host              \$host;
        proxy_set_header X-Real-IP         \$remote_addr;
        proxy_set_header X-Forwarded-For   \$proxy_add_x_forwarded_for;
        proxy_set_header X-Forwarded-Proto \$scheme;
        proxy_cache_bypass \$http_upgrade;
    }

    location /health {
        proxy_pass http://localhost:${APP_PORT}/health;
        proxy_http_version 1.1;
        proxy_set_header Host \$host;
        access_log off;
    }
}
NGINXEOF

log "Testing Nginx configuration..."
sudo nginx -t || error "Nginx config test failed!"
success "Nginx configuration is valid"

log "Starting & enabling Nginx..."
sudo systemctl start nginx
sudo systemctl enable nginx
success "Nginx started and enabled"

# =============================================================================
section "STEP 7: Verification"
# =============================================================================
sleep 3  # Give app time to fully start

PUBLIC_IP=$(curl -s http://169.254.169.254/latest/meta-data/public-ipv4 2>/dev/null || echo "localhost")

log "Checking Nginx status..."
sudo systemctl is-active --quiet nginx && success "Nginx: Running" || error "Nginx: Not running"

log "Checking PM2 status..."
pm2 list

log "Testing localhost:${APP_PORT} (direct)..."
DIRECT=$(curl -s -o /dev/null -w "%{http_code}" http://localhost:${APP_PORT}/ 2>/dev/null)
[ "$DIRECT" = "200" ] && success "Direct app access: HTTP $DIRECT" || warn "Direct app: HTTP $DIRECT"

log "Testing localhost:80 (through Nginx)..."
NGINX=$(curl -s -o /dev/null -w "%{http_code}" http://localhost/ 2>/dev/null)
[ "$NGINX" = "200" ] && success "Nginx proxy access: HTTP $NGINX" || warn "Nginx proxy: HTTP $NGINX"

log "Testing /health endpoint..."
HEALTH=$(curl -s http://localhost/health 2>/dev/null)
echo "$HEALTH" | grep -q "healthy" && success "Health check: Passing" || warn "Health check: Not responding"

# =============================================================================
section "DEPLOYMENT COMPLETE"
# =============================================================================
echo ""
echo -e "  ${GREEN}Your app is live!${NC}"
echo ""
echo -e "  ${BLUE}Public URL:${NC}    http://${PUBLIC_IP}"
echo -e "  ${BLUE}Health Check:${NC}  http://${PUBLIC_IP}/health"
echo ""
echo -e "  ${YELLOW}Useful commands:${NC}"
echo "  pm2 logs myapp          → View app logs"
echo "  pm2 monit               → Live monitoring"
echo "  pm2 restart myapp       → Restart app"
echo "  sudo systemctl status nginx → Nginx status"
echo ""
