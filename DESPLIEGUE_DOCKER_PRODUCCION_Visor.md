# Despliegue a Produccion en Contenedor Docker

Esta guia describe, paso a paso, como empaquetar y desplegar esta aplicacion en produccion usando Docker.

## 1) Alcance y consideraciones de esta app

- La app es estatica (archivos HTML/JS/CSS/assets).
- El archivo `index.html` usa `base href="./cdn/32/"`. // este numero 32 se debe mantener, en las nuevas plantillas que se descarguen dese exb se debe modificar
- La configuracion actual en `web.config` (IIS) define:
  - Tipos MIME para extensiones como `.json`, `.wasm`, `.woff2`, etc.
  - Cache corta para `index.html` (1 minuto).
  - Cache larga para `/cdn` (365 dias).

Para Docker en Linux se recomienda Nginx, replicando esas reglas.

## 2) Requisitos previos

- Docker 24+ instalado en el equipo de build.
- Acceso a un registro de imagenes (Docker Hub, ACR, ECR, GHCR, etc.).
- Acceso al servidor/cluster donde correra el contenedor.

## 3) Crear archivo Dockerfile

Crear un archivo llamado `Dockerfile` en la raiz del proyecto con este contenido:

```dockerfile
FROM nginx:1.27-alpine

# Copiar configuracion Nginx para produccion
COPY docker/nginx/default.conf /etc/nginx/conf.d/default.conf

# Copiar la app estatica
COPY . /usr/share/nginx/html

# Puerto HTTP dentro del contenedor
EXPOSE 80

# Healthcheck basico
HEALTHCHECK --interval=30s --timeout=5s --start-period=20s --retries=3 \
  CMD wget -qO- http://127.0.0.1/ >/dev/null 2>&1 || exit 1

CMD ["nginx", "-g", "daemon off;"]
```

## 4) Crear configuracion Nginx de produccion

Crear la carpeta `docker/nginx` y luego el archivo `docker/nginx/default.conf`:

```nginx
server {
  listen 80;
  server_name _;

  root /usr/share/nginx/html;
  index index.html;

  # Tipos MIME clave para esta app
  types {
    application/wasm wasm;
    application/json json;
    application/font-woff woff;
    application/font-woff2 woff2;
    application/x-protobuf pbf;
    application/octet-stream ttf otf wsv;
  }

  # Cache corto para index (equivalente a web.config)
  location = /index.html {
    expires 60s;
    add_header Cache-Control "public, max-age=60";
    try_files $uri =404;
  }

  # Cache largo para cdn (equivalente a web.config)
  location /cdn/ {
    expires 365d;
    add_header Cache-Control "public, max-age=31536000, immutable";
    try_files $uri =404;
  }

  # SPA fallback (si se usan rutas de cliente)
  location / {
    try_files $uri $uri/ /index.html;
  }

  # Compresion basica
  gzip on;
  gzip_types text/plain text/css application/javascript application/json application/xml image/svg+xml;
  gzip_min_length 1024;
}
```

## 5) Crear .dockerignore

Para reducir tamano de imagen y evitar incluir archivos no necesarios, crear `.dockerignore` en la raiz:

```gitignore
.git
.gitignore
.vscode
.idea
node_modules
*.log
coverage
.nyc_output
```

## 6) Construir imagen de produccion

Desde la raiz del proyecto, ejecutar:

```bash
docker build -t sig-quindio-visor:1.0.0 .
```

Validar que la imagen existe:

```bash
docker images | grep sig-quindio-visor
```

## 7) Prueba local del contenedor

Ejecutar localmente:

```bash
docker run --name sig-quindio-visor -p 8080:80 --restart unless-stopped -d sig-quindio-visor:1.0.0
```

Probar en navegador:

- http://localhost:8080

Validar headers de cache:

```bash
curl -I http://localhost:8080/index.html
curl -I http://localhost:8080/cdn/32/index.js
```

Detener y eliminar contenedor de prueba:

```bash
docker stop sig-quindio-visor
docker rm sig-quindio-visor
```

## 8) Publicar imagen en registro

Ejemplo con Docker Hub:

```bash
docker tag sig-quindio-visor:1.0.0 TU_USUARIO/sig-quindio-visor:1.0.0
docker push TU_USUARIO/sig-quindio-visor:1.0.0
```

## 9) Desplegar en servidor con Docker Compose

Crear archivo `docker-compose.yml` en el servidor:

```yaml
services:
  visor:
    image: TU_USUARIO/sig-quindio-visor:1.0.0
    container_name: sig-quindio-visor
    restart: unless-stopped
    ports:
      - "80:80"
    healthcheck:
      test: ["CMD", "wget", "-qO-", "http://127.0.0.1/"]
      interval: 30s
      timeout: 5s
      retries: 3
      start_period: 20s
```

Levantar servicio:

```bash
docker compose up -d
```

Ver estado:

```bash
docker compose ps
docker logs sig-quindio-visor --tail 100
```

## 10) HTTPS y dominio (recomendado para produccion)

Opciones recomendadas:

- Poner un reverse proxy delante (Nginx, Traefik, Caddy) con certificados TLS.
- Usar un balanceador del proveedor cloud con terminacion TLS.

Nota importante: si la app usa service workers, HTTPS es requisito en produccion.

## 11) Actualizaciones y rollback

### Actualizar version

1. Construir nueva imagen con nuevo tag (ejemplo `1.0.1`).
2. Publicar al registro.
3. Cambiar tag en `docker-compose.yml`.
4. Ejecutar `docker compose up -d`.

### Rollback

- Revertir al tag anterior y volver a ejecutar `docker compose up -d`.

## 12) Checklist final de salida a produccion

- Imagen versionada por tag (no usar `latest` para produccion).
- Healthcheck en estado `healthy`.
- Cache de `/cdn` y `index.html` validado.
- HTTPS activo.
- Logs y monitoreo basico habilitados.
- Procedimiento de rollback probado.

## 13) Ajustes si se despliega bajo subruta

Actualmente la app esta orientada a raiz (`/`) y con `base href="./cdn/32/"`.
Si se publica bajo subruta (por ejemplo `/visor/`):

- Ajustar `mountPath` en `index.html`.
- Ajustar `base href` para que resuelva correctamente recursos.
- Ajustar reglas de proxy/rewrite para esa subruta.

---

Con estos pasos, la app queda desplegada en un contenedor Docker con configuracion apta para produccion y comportamiento de cache consistente con la configuracion actual del proyecto.
