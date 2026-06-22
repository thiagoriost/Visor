FROM nginx:1.27-alpine

# Production Nginx config aligned with current web.config behavior
RUN cat > /etc/nginx/conf.d/default.conf <<'EOF'
server {
  listen 80;
  server_name _;

  root /usr/share/nginx/html;
  index index.html;

  types {
    application/wasm wasm;
    application/json json;
    application/font-woff woff;
    application/font-woff2 woff2;
    application/x-protobuf pbf;
    application/octet-stream ttf otf wsv;
  }

  location = /index.html {
    expires 60s;
    add_header Cache-Control "public, max-age=60";
    try_files $uri =404;
  }

  location /cdn/ {
    expires 365d;
    add_header Cache-Control "public, max-age=31536000, immutable";
    try_files $uri =404;
  }

  location / {
    try_files $uri $uri/ /index.html;
  }

  gzip on;
  gzip_types text/plain text/css application/javascript application/json application/xml image/svg+xml;
  gzip_min_length 1024;
}
EOF

COPY . /usr/share/nginx/html

EXPOSE 80

HEALTHCHECK --interval=30s --timeout=5s --start-period=20s --retries=3 \
  CMD wget -qO- http://127.0.0.1/ >/dev/null 2>&1 || exit 1

CMD ["nginx", "-g", "daemon off;"]
