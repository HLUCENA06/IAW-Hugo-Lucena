#!/bin/sh
# Arranque del contenedor «php»: la primera vez copia WordPress a www/cumbres (si está vacía) y arranca PHP-FPM.
set -e
if [ ! -e /var/www/cumbres/index.php ]; then
    mkdir -p /var/www/cumbres; cp -a /opt/wordpress/. /var/www/cumbres/; echo "Copiado WordPress → /var/www/cumbres"
fi
chown 1000:1000 /var/www/cumbres
socat TCP-LISTEN:8454,fork,reuseaddr,bind=127.0.0.1 TCP:nginx:8454 &   # WordPress → sí mismo (ver compose.yaml)
exec php-fpm
