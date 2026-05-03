Application code
// app.js
const express = require('express');
const app = express();
const port = process.env.PORT || 8080;
 
app.get('/', (req, res) => {
  res.json({
    message: 'Week 2 Deployment Lab',
    hostname: process.env.HOSTNAME,
    uptime: process.uptime(),
    environment: process.env.NODE_ENV || 'development'
  });
});
 
app.get('/health', (req, res) => {
  res.json({ status: 'healthy', timestamp: new Date() });
});
 
app.listen(port, '0.0.0.0' () => {
  console.log(`Server running on port ${port}`);
});

-------------------

Deployment script
#!/bin/bash

# Update system
sudo yum update -y

# Install Node.js
curl -sL https://rpm.nodesource.com/setup_18.x | sudo bash -
sudo yum install -y nodejs

# Create app directory
mkdir -p ~/app
cd ~/app

# Initialize project
npm init -y

# Install dependencies
npm install express

# Install PM2
sudo npm install -g pm2

# Start application
pm2 start app.js --name myapp

# Enable PM2 on startup
pm2 startup
pm2 save

# Install Nginx
sudo yum install -y nginx

# Configure Nginx
sudo tee /etc/nginx/conf.d/app.conf <<EOF
server {
    listen 80;

    location / {
        proxy_pass http://localhost:8080;
        proxy_http_version 1.1;
        proxy_set_header Host \$host;
    }
}
EOF

# Start Nginx
sudo systemctl start nginx
sudo systemctl enable nginx

--------------------

Nginx configuration
server {
    listen 80;

    location / {
        proxy_pass http://localhost:8080;
        proxy_http_version 1.1;
        proxy_set_header Host $host;
    }
}

--------------------

PM2 configuration
module.exports = {
  apps: [
    {
      name: "myapp",
      script: "app.js",
      env: {
        NODE_ENV: "production",
        PORT: 8080
      }
    }
  ]
};

README with process
## 🏗️ Architecture

```
Client (Browser)
        ↓
     Nginx (Port 80)
        ↓
 Node.js App (Port 8080)
        ↓
     PM2 (Process Manager)
```

---

## Step-by-Step Deployment

### 1. Launch EC2 Instance

* Created an AWS EC2 instance using Amazon Linux
* Configured Security Group:

  * Port 22 (SSH)
  * Port 80 (HTTP)
  * Port 8080 (App testing)

---

### 2. Connect to EC2

---

### 3. Install Node.js

```bash
curl -sL https://rpm.nodesource.com/setup_18.x | sudo bash -
sudo yum install -y nodejs
```

---

### 4. Create Application

```bash
mkdir ~/app && cd ~/app
npm init -y
npm install express
```

Created `app.js` with:

* `/` endpoint
* `/health` endpoint

---

### 5. Run Application (Initial Test)

```bash
node app.js
```

---

### 6. Install PM2

```bash
sudo npm install -g pm2
pm2 start app.js --name myapp
pm2 startup
pm2 save
```

---

### 7. Configure Nginx

```bash
sudo yum install -y nginx
```

Created config:

```nginx
server {
    listen 80;

    location / {
        proxy_pass http://localhost:8080;
        proxy_http_version 1.1;
        proxy_set_header Host $host;
    }
}
```

Start service:

```bash
sudo systemctl start nginx
sudo systemctl enable nginx
```

---

### 8. Test Application

* Browser: `http://<public-ip>`
* Health check: `http://<public-ip>/health`

---

## Issues Encountered & Fixes

### Issue 1: App not starting

**Error:**

```
Error: Cannot find module '/home/ec2-user/app/app.js'
```

**Cause:**

* The `app.js` file did not exist in the directory.

**Fix:**

* Created the file manually using `nano app.js`.

---

### Issue 2: Server not responding (timeout)

**Error:**

```
ERR_CONNECTION_TIMED_OUT
```

**Cause:**

* Application was not running.

**Fix:**

* Started the app using:

```bash
node app.js
```

---

### Issue 3: curl localhost failed

**Error:**

```
curl: (7) Failed to connect to localhost port 8080
```

**Cause:**

* The Node.js process was stopped manually using `CTRL + C`.

**Fix:**

* Kept the server running or used PM2:

```bash
pm2 start app.js
```

---

### Issue 4: PM2 script not found

**Error:**

```
[PM2][ERROR] Script not found: app.js
```

**Cause:**

* File was missing or wrong directory.

**Fix:**

* Ensured `app.js` exists in `~/app` before starting PM2.

---

### Issue 5: App running but not reachable

**Cause:**

* App was not listening on all interfaces.

**Fix:**
Updated:

```js
app.listen(port, '0.0.0.0', () => {
```

---

## 📊 Monitoring

Used PM2:

```bash
pm2 status
pm2 logs
pm2 monit
```

---

## ✅ Final Result

* Application is accessible via public IP
* Nginx successfully proxies requests
* PM2 ensures uptime and restart on reboot
* Health endpoint confirms application status


