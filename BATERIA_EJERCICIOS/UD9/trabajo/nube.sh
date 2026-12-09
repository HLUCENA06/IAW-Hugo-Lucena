#!/usr/bin/env bash
# nube.sh — Deja el Nextcloud de la junta como lo quieren, con occ. Se lanza DENTRO de «nube», como www-data:
#   ./bateria.sh nube
# Como montar.sh en la UD8: se tiene que poder lanzar las veces que haga falta (idempotente).
set -euo pipefail
occ() { php /var/www/html/occ "$@"; }
N=https://nube.localhost:8455

echo "— Bloque 2 · Instalar Nextcloud —"
# ✍️ 2.2 · Instalar SOLO si no está instalado (occ status --output=json dice "installed":true o false) con
#    occ maintenance:install: base MariaDB (mysql) en «db», la base y el usuario de sql/bloque2.sql, y el administrador
#    «administracion» con la contraseña Admin-Cumbres-2026

# ✍️ 2.3 · Nextcloud solo responde a los nombres que conoce: añade nube.localhost:8455 a trusted_domains (posición 1)

# ✍️ 2.4 y 2.5 · Detrás de Nginx: que todas sus direcciones salgan con https (overwriteprotocol) y, para lo que hace
#    sin navegador (cron, correos), su dirección pública (overwrite.cli.url)

echo "— Bloque 3 · Apps y ajustes —"
# ✍️ 3.1 · Una app por necesidad: calendar (las salidas), contacts (los socios), deck (las tareas de la junta) y
#    spreed (Talk: el chat). Si ya está instalada, occ app:install falla: entonces, occ app:enable

# ✍️ 3.2 · Las tareas de fondo con cron de verdad (occ background:cron) y una pasada ya: php -f /var/www/html/cron.php

# ✍️ 3.3 · Caché en memoria APCu (memcache.local = \OC\Memcache\APCu) y región del teléfono ES (default_phone_region)

# ✍️ 3.4 · En español para todos: default_language es y default_locale es_ES

echo "— Bloque 5 · Conectar con Keycloak —"
# ✍️ 5.3 · Fiarse de la CA de pruebas (occ security:certificates:import /lab/ca.crt), dejar que hable con
#    servidores «locales» (allow_local_remote_servers, booleano true) y la app user_oidc

# ✍️ 5.4 · El proveedor «keycloak»: occ user_oidc:provider keycloak --clientid=… --clientsecret=… --discoveryuri=…
#    con el usuario de Keycloak como nombre (preferred_username) y sus grupos (groups)

echo "✔ nube.sh: terminado"
