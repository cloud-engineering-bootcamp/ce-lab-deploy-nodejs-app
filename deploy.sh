#!/bin/bash

echo "=== DESPLEGANDO NODE.JS APP ==="

# Instalar dependencias
npm install

# Iniciar con PM2
pm2 stop myapp 2>/dev/null
pm2 delete myapp 2>/dev/null
pm2 start app.js --name myapp
pm2 save

# Configurar Nginx
sudo cp nginx.conf /etc/nginx/sites-available/myapp
sudo ln -sf /etc/nginx/sites-available/myapp /etc/nginx/sites-enabled/
sudo rm -f /etc/nginx/sites-enabled/default
sudo nginx -t && sudo service nginx restart

echo "=== DESPLIEGUE COMPLETADO ==="