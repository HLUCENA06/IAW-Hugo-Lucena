#!/bin/sh
# 👀 Instala WordPress la PRIMERA vez y deja activos el tema hijo y el plugin del club.
# Se puede lanzar todas las veces que haga falta: si ya está instalado, solo se asegura de lo activo.
set -eu
cd /var/www/web
if ! wp core is-installed 2>/dev/null; then
    wp core install --url="$WEB_URL" --title="Club de Montaña Las Cumbres" \
        --admin_user=admin --admin_password="$WEB_ADMIN_CLAVE" --admin_email=junta@cumbres.example --skip-email
    wp rewrite structure '/%postname%/'
    wp option update cumbres_proxima "Pico Veleta, 14/3"
fi
wp theme activate cumbres-hijo
wp plugin activate cumbres-salidas
echo "Instalada: $(wp option get home) · tema $(wp option get stylesheet) · versión ${WEB_VERSION:-?}"
