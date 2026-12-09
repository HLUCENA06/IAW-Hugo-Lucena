#!/usr/bin/env bash
# preparar.sh — Deja la web del club como al final de la batería UD7, para que nadie dependa de haberla acabado:
# instalada (prefijo cum_), presidencia, secretaria, guia y socio, enlaces permanentes, zona horaria, sin editor de
# ficheros… Y con lo que trae una web de unos meses: el administrador que la montó («antiguo») y sus entradas, plugins y
# temas que sobran, y Contact Form 7 sin activar y sin actualizar. Lo lanza ./bateria.sh arrancar (solo la 1.ª vez).
set -euo pipefail
cd "$(dirname "$0")"
ROOTPW=raiz-de-la-bateria
U=https://cumbres.localhost:8454
wp() { docker compose exec -T admin wp "$@"; }
for _ in $(seq 1 60); do [ -e www/cumbres/index.php ] && break; sleep 1; done
docker compose exec -T db mariadb -uroot -p"$ROOTPW" >/dev/null <<'SQL'
CREATE DATABASE IF NOT EXISTS cumbres CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci;
CREATE USER IF NOT EXISTS 'cumbres_web'@'%' IDENTIFIED BY 'Web-Cumbres-2026';
GRANT ALL PRIVILEGES ON cumbres.* TO 'cumbres_web'@'%';
DROP USER IF EXISTS 'root'@'%';
SQL
[ -f www/cumbres/wp-config.php ] || wp config create --dbname=cumbres --dbuser=cumbres_web --dbpass=Web-Cumbres-2026 \
    --dbhost=db --dbprefix=cum_ --locale=es_ES >/dev/null
if wp core is-installed >/dev/null 2>&1; then echo "La web del club ya estaba preparada."; exit 0; fi
echo "Preparando la web del club como al final de la batería UD7 (unos 20 s)…"
wp core install --url="$U" --title="Club de Montaña Las Cumbres" --admin_user=presidencia \
    --admin_password=Presidencia-Cumbres-2026 --admin_email=presidencia@cumbres.localhost --skip-email >/dev/null
wp option update blog_public 0 >/dev/null
wp rewrite structure '/%postname%/' >/dev/null
wp option update timezone_string Europe/Madrid >/dev/null
wp option update users_can_register 0 >/dev/null
wp option update default_role subscriber >/dev/null
wp config set DISALLOW_FILE_EDIT true --raw >/dev/null
chmod 640 www/cumbres/wp-config.php
for u in "secretaria editor Secretaría" "guia author Guía" "socio contributor Socio" "antiguo administrator Webmaster"; do
    set -- $u
    wp user create "$1" "$1@cumbres.localhost" --role="$2" --display_name="$3" --user_pass="$3-Cumbres-2026" >/dev/null
done
cat=$(wp term create category Salidas --slug=salidas --porcelain)
entrada() {  # entrada AUTOR "título" "texto"
    wp post create --post_type=post --post_status=publish --post_author="$(wp user get "$1" --field=ID)" \
        --post_category="$cat" --post_title="$2" --post_content="<!-- wp:paragraph --><p>$3</p><!-- /wp:paragraph -->" >/dev/null
}
entrada antiguo "Bienvenidos a la nueva web" "Ya tenemos web. Las salidas, las fotos y quiénes somos: <a href=\"$U/quienes-somos/\">$U/quienes-somos/</a>."
entrada antiguo "Calendario de salidas de 2026" "El calendario del año, en <a href=\"$U/category/salidas/\">la categoría Salidas</a>."
entrada guia "Subida al Pico del Águila" "Domingo de cielo despejado: 18 socios en la cima a las 11:30."
wp plugin install contact-form-7 --version=6.2.3 >/dev/null 2>&1      # sin activar y sin actualizar
echo "✔ La web del club, como al final de la batería UD7: $U (presidencia / Presidencia-Cumbres-2026)"
