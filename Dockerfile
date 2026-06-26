FROM nginx:1.27-alpine
 
RUN cat > /etc/nginx/conf.d/default.conf <<'EOF'
server {
    listen 80;
    server_name _;
 
    root /usr/share/nginx/html;
    index index.html;
 
    location /visor/ {
        alias /usr/share/nginx/html/;
        try_files $uri $uri/ /visor/index.html;
    }
 
    location /visor/cdn/ {
        alias /usr/share/nginx/html/cdn/;
        expires 365d;
        add_header Cache-Control "public, max-age=31536000, immutable";
    }
 
    location = / {
        return 301 /visor/;
    }
 
    gzip on;
}
EOF
 
COPY . /usr/share/nginx/html
 
EXPOSE 80
 
CMD ["nginx", "-g", "daemon off;"]