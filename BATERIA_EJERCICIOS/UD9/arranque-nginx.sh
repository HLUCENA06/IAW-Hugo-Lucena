#!/bin/sh
# Arranque del contenedor «nginx»: enlaza TODOS los sitios de servidor/nginx (*.conf) y arranca Nginx.
# Un sitio nuevo con Nginx ya en marcha: ln -s … en sites-enabled y nginx -s reload (o docker compose restart nginx).
set -e
for f in /etc/nginx/sites-available/*.conf; do [ -e "$f" ] && ln -sf "$f" /etc/nginx/sites-enabled/; done
exec nginx -g 'daemon off;'
