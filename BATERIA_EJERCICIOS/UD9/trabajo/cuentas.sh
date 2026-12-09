#!/usr/bin/env bash
# cuentas.sh — Las cuentas del club en Keycloak, con kcadm.sh. Se lanza DENTRO de «sso»:  ./bateria.sh cuentas
# Idempotente, como nube.sh: antes de crear algo, se pregunta si ya existe.
set -euo pipefail
kc() { /opt/keycloak/bin/kcadm.sh "$@"; }
id_de() { kc get "$1" -r cumbres -q "$2" --fields id --format csv --noquotes | head -n1; }   # id_de users username=guia

# 👀 4.1 · Entrar como el administrador de «master» y crear el realm «cumbres» (el «reino» de las cuentas del club)
kc config credentials --server http://localhost:8080 --realm master --user admin --password Admin-Sso-2026
kc get realms/cumbres >/dev/null 2>&1 ||
    kc create realms -s realm=cumbres -s enabled=true -s displayName="Club de Montaña Las Cumbres"

# ✍️ 4.2 · El realm, en español: internationalizationEnabled=true, supportedLocales=["es","en"] y defaultLocale=es
#    (kc update realms/cumbres -s …)

# ✍️ 4.3 · Los grupos «junta» y «guias». Para saber si ya existe:  kc get groups -r cumbres -q search=junta …

# ✍️ 4.4 · Las personas: presidencia y tesoreria (junta) y guia (guias), con correo NOMBRE@cumbres.localhost
#    verificado, activas y con contraseña Presidencia-Cumbres-2026, Tesoreria-Cumbres-2026 y Guia-Cumbres-2026
#    (kc create users … · kc set-password … · y al grupo: kc update users/ID_USUARIO/groups/ID_GRUPO -r cumbres -n)

# ✍️ 4.5 · Contraseñas de 10 caracteres como mínimo: passwordPolicy = length(10)

# ✍️ 5.1 · El cliente «nextcloud»: confidencial (publicClient=false), secreto Secreto-Nextcloud-Cumbres, el flujo
#    estándar (standardFlowEnabled=true) y UNA dirección de vuelta exacta:
#    https://nube.localhost:8455/apps/user_oidc/code

# ✍️ 5.2 · Que el token lleve los grupos: un «mapper» del cliente, oidc-group-membership-mapper, con claim.name=groups
#    y full.path=false

echo "✔ cuentas.sh: terminado"
