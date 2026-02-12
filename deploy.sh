#!/bin/bash

# Exit immediately if something fails
set -e

echo "Starting deployment..."

# Update system
sudo yum update -y

# Install Node.js
curl -sL https://rpm.nodesource.com/setup_18.x | sudo bash -
sudo yum install -y nodejs

# Create app directory
mkdir -p ~/app
cd ~/app

# Install dependencies
npm install express

# Install PM2
sudo npm install -g pm2

# Start app with PM2
pm2 start app.js --name myapp
pm2 save
pm2 startup systemd -u ec2-user --hp /home/ec2-user

echo "Deployment complete"

chmod +x scripts/deploy.sh

