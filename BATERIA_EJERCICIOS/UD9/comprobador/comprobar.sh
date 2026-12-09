#!/usr/bin/env bash
# Comprobador de la batería UD9 (el espacio de trabajo de la junta del Club Las Cumbres). ./bateria.sh comprobar [N]
# Nextcloud por dentro con occ, Keycloak por dentro con kcadm.sh, la base de datos como root dentro de «db» y, desde
# «cliente», lo que vería un navegador: las dos webs por HTTPS y un inicio de sesión completo (nube → sso → nube).
# No da la solución: dice qué caso falla, qué ha salido y, si es una trampa conocida, cuál es.
set -u
cd "$(dirname "$0")/.."
SOLO=${1:-}
N=https://nube.localhost:8455
S=https://sso.localhost:8455
ROOTPW=raiz-de-la-bateria
V=$'\e[32m'; R=$'\e[31m'; A=$'\e[33m'; G=$'\e[90m'; X=$'\e[0m'; B=$'\e[1m'

occ() { docker compose exec -T -u www-data nube php occ "$@" 2>/dev/null | tr -d '\r'; }
kc()  { docker compose exec -T sso /opt/keycloak/bin/kcadm.sh "$@" 2>/dev/null | tr -d '\r'; }
sql() { docker compose exec -T db mariadb -uroot -p"$ROOTPW" -N -B -e "$1" 2>/dev/null; }
web() { docker compose exec -T cliente curl -s --cacert /lab/ca.crt --max-time 30 "$@" 2>/dev/null; }
codigo() { web -o /dev/null -w '%{http_code}' "$@"; }

if ! docker compose ps --status running -q cliente 2>/dev/null | grep -q .; then
    echo "${R}✘ La batería no está arrancada.${X} Primero: ${B}./bateria.sh arrancar${X}"; exit 1
fi
if ! salida=$(docker compose exec -T nginx nginx -t 2>&1); then
    echo "${R}✘ servidor/nginx/espacio.conf tiene un error y Nginx no lo acepta (nginx -t):${X}"
    grep -E 'emerg|error' <<<"$salida" | sed 's/^/    /'; exit 1
fi
docker compose exec -T nginx nginx -s reload >/dev/null 2>&1; sleep 0.5
kc config credentials --server http://localhost:8080 --realm master --user admin --password Admin-Sso-2026 >/dev/null ||
    echo "  ${A}(Keycloak aún no responde: espera unos segundos y vuelve a probar)${X}"
echo "${G}→ nginx -t ✔ · Nginx recargado${X}"

ok=0; total=0; bok=0; btot=0; primero_dado=0; MSG=""; TRAMPA=""
declare -A EMPEZAR=(
  [1.2]="En el server de sso.localhost de servidor/nginx/espacio.conf: proxy_pass http://sso:8080; y las cabeceras, como en el de Nextcloud (el ejemplo 👀)."
  [1.3]="add_header Strict-Transport-Security \"max-age=15552000\" always; en el server de Keycloak, como en el de Nextcloud."
  [2.1]="En sql/bloque2.sql: CREATE DATABASE IF NOT EXISTS …, CREATE USER IF NOT EXISTS 'nube'@'%' … y GRANT ALL PRIVILEGES ON nube.* … Después: ./bateria.sh sql"
  [2.2]="En nube.sh: occ status --output=json | grep -q '\"installed\":true' || occ maintenance:install --database=mysql --database-host=… (apartado 2.2 de la UD9). Después: ./bateria.sh nube"
  [2.3]="occ config:system:set trusted_domains 1 --value=nube.localhost:8455"
  [2.4]="occ config:system:set overwriteprotocol --value=https (apartado 2.3 de la UD9)."
  [2.5]="occ config:system:set overwrite.cli.url --value=\"\$N\""
  [3.1]="for a in calendar contacts deck spreed; do occ app:install \"\$a\" || occ app:enable \"\$a\"; done"
  [3.2]="occ background:cron y php -f /var/www/html/cron.php (apartado 4 de la UD9)."
  [3.3]="occ config:system:set memcache.local --value='\\OC\\Memcache\\APCu' y default_phone_region --value=ES"
  [3.4]="occ config:system:set default_language --value=es y default_locale --value=es_ES"
  [4.2]="En cuentas.sh: kc update realms/cumbres -s internationalizationEnabled=true -s 'supportedLocales=[\"es\",\"en\"]' -s defaultLocale=es. Después: ./bateria.sh cuentas"
  [4.3]="for g in junta guias; do [ -n \"\$(kc get groups -r cumbres -q search=\$g --fields id --format csv --noquotes)\" ] || kc create groups -r cumbres -s name=\$g; done"
  [4.4]="kc create users -r cumbres -s username=… -s email=… -s emailVerified=true -s enabled=true, kc set-password …, y al grupo con kc update users/ID/groups/ID_GRUPO -r cumbres -n (apartado 6 de la UD9)."
  [4.5]="kc update realms/cumbres -s 'passwordPolicy=length(10)'"
  [5.1]="kc create clients -r cumbres -s clientId=nextcloud -s publicClient=false -s secret=… -s standardFlowEnabled=true -s 'redirectUris=[\"…\"]' (apartado 8.1 de la UD9)."
  [5.2]="kc create clients/ID/protocol-mappers/models -r cumbres -s name=grupos -s protocol=openid-connect -s protocolMapper=oidc-group-membership-mapper -s 'config={…}'"
  [5.3]="occ security:certificates:import /lab/ca.crt · occ config:system:set allow_local_remote_servers --type=boolean --value=true · occ app:install user_oidc (apartado 8.2)."
  [5.4]="occ user_oidc:provider keycloak --clientid=nextcloud --clientsecret=… --discoveryuri=$S/realms/cumbres/.well-known/openid-configuration --unique-uid=0 --mapping-uid=preferred_username --group-provisioning=1 --mapping-groups=groups"
  [6.1]="Si todo lo de antes está en verde y esto no: ./bateria.sh logs (el log de Nextcloud dice qué ha fallado al hablar con Keycloak)."
)

bloque() { cierre_bloque; ACTUAL=$1; if [ -z "$SOLO" ] || [ "$SOLO" = "$1" ]; then echo; echo "${B}Bloque $1 · $2${X}"; fi; }
cierre_bloque() {
    if [ -n "${ACTUAL:-}" ] && { [ -z "$SOLO" ] || [ "$SOLO" = "$ACTUAL" ]; }; then echo "  ${G}— bloque $ACTUAL: $bok de $btot${X}"; fi
    bok=0; btot=0; ACTUAL=""
}
check() {
    local id=$1 tipo=$2 nombre=$3; shift 3
    [ -n "$SOLO" ] && [ "$SOLO" != "$ACTUAL" ] && return 0
    total=$((total+1)); btot=$((btot+1)); MSG=""; TRAMPA=""
    if "$@"; then ok=$((ok+1)); bok=$((bok+1)); printf '  %s✔%s %-4s %s %s\n' "$V" "$X" "$id" "$tipo" "$nombre"
    else
        printf '  %s✘%s %-4s %s %s\n' "$R" "$X" "$id" "$tipo" "$nombre"
        [ -n "$MSG" ] && printf '         %s\n' "$MSG"
        [ -n "$TRAMPA" ] && printf '         %s⚠️  Error típico: %s%s\n' "$A" "$TRAMPA" "$X"
        if [ -n "${EMPEZAR[$id]:-}" ] && { [ -n "$SOLO" ] || [ "$primero_dado" = 0 ]; }; then
            printf '         %s💡 Para empezar: %s%s\n' "$A" "${EMPEZAR[$id]}" "$X"; [ -z "$SOLO" ] && primero_dado=1
        fi
    fi
}
pred() {
    local id=$1 esperado=$2 porque=$3 resp norm
    resp=$(sed -n "s/^${id//./\\.}[[:space:]]*=[[:space:]]*//p" predicciones.txt 2>/dev/null | head -1 | tr -d '\r')
    norm=$(tr '[:upper:]' '[:lower:]' <<<"$resp" | tr -d " '\"." | sed 's/^sí$/si/'); [ "$esperado" = sí ] && esperado=si
    [ -n "$norm" ] || { MSG="Sin contestar: escribe tu respuesta en predicciones.txt, después de «$id =»."; return 1; }
    if [ "$norm" = "$esperado" ]; then [ -n "$SOLO" ] && MSG_OK="$porque"; return 0; fi
    MSG="Has puesto «$resp»: no es eso."; [ -n "$SOLO" ] && MSG="$MSG $porque"; return 1
}
check_pred() { MSG_OK=""; check "$1" "🔮" "$2" pred "$1" "$3" "$4"; [ -n "$MSG_OK" ] && printf '         %s%s%s\n' "$G" "$MSG_OK" "$X"; return 0; }
instalada() { occ status --output=json | grep -q '"installed":true'; }
id_de() { kc get "$1" -r cumbres -q "$2" --fields id --format csv --noquotes | head -n1; }

# ═════════════ Bloque 1 · Un Nginx delante de los dos ═════════════
b1_nube() { web "$N/status.php" | grep -q '"installed"'; }
b1_sso() {
    local c; c=$(codigo "$S/realms/master")
    MSG="$S/realms/master da $c."
    [ "$c" = 200 ] && web "$S/realms/master" | grep -q '"realm":"master"' && return 0
    [ "$c" = 404 ] && TRAMPA="Ese 404 es de Nginx: el server de sso.localhost no manda la petición a ningún sitio (falta proxy_pass)."
    [ "$c" = 502 ] && TRAMPA="502: Nginx no llega a Keycloak. El contenedor se llama sso y escucha en el 8080 (por HTTP)."
    return 1
}
b1_hsts() {
    web -D - -o /dev/null "$S/realms/master" | grep -qi '^strict-transport-security: *max-age=' && return 0
    MSG="La respuesta de sso.localhost no lleva Strict-Transport-Security."; return 1
}

bloque 1 "Un Nginx delante de los dos"
check 1.1 "👀" "nube.localhost responde por HTTPS, a través de Nginx" b1_nube
check 1.2 "✍️" "sso.localhost llega a Keycloak, a través de Nginx" b1_sso
check 1.3 "✍️" "…y con HSTS: a partir de ahora, solo HTTPS" b1_hsts
check_pred 1.a "¿Llega tu navegador al 8080 de Keycloak sin pasar por Nginx?" no "No: sso solo está en la red «interna» y no publica ningún puerto. La única puerta es Nginx (y el HTTPS, una sola vez, ahí)."
check_pred 1.b "¿Hace falta un certificado para cada nombre?" no "No: uno solo vale para los dos, porque lleva los dos nombres (Subject Alternative Name: nube.localhost, sso.localhost). Let's Encrypt también los da así."
cierre_bloque

# ═════════════ Bloque 2 · Instalar Nextcloud ═════════════
b2_bd() {
    local cs g; cs=$(sql "SELECT DEFAULT_CHARACTER_SET_NAME FROM information_schema.SCHEMATA WHERE SCHEMA_NAME='nube'")
    [ -n "$cs" ] || { MSG="No existe la base nube. ¿Has aplicado el fichero? ./bateria.sh sql"; return 1; }
    g=$(sql "SHOW GRANTS FOR 'nube'@'%'") || { MSG="No existe el usuario 'nube'@'%'."; return 1; }
    MSG="Base nube en $cs · permisos: $(grep -o 'GRANT [^`]* ON [^ ]*' <<<"$g" | grep -v USAGE | paste -sd'; ')"
    grep -q 'GRANT ALL PRIVILEGES ON \*\.\*' <<<"$g" && {
        TRAMPA="ON *.* es TODO el servidor: Nextcloud solo necesita su base (ON nube.*)."; return 1; }
    [ "$cs" = utf8mb4 ] && grep -q 'ALL PRIVILEGES ON `nube`\.\*' <<<"$g"
}
b2_instalado() {
    instalada || { MSG="Nextcloud sin instalar."; return 1; }
    local t u h a; t=$(occ config:system:get dbtype); u=$(occ config:system:get dbuser); h=$(occ config:system:get dbhost)
    a=$(occ user:list --output=json | grep -o '"administracion"')
    MSG="dbtype=$t · dbuser=$u · dbhost=$h · administrador «administracion»: $([ -n "$a" ] && echo sí || echo no)"
    [ "$u" = root ] && TRAMPA="Nextcloud nunca entra como root: con el usuario nube del 2.1."
    [ "$t" = mysql ] && [ "$u" = nube ] && [ "$h" = db ] && [ -n "$a" ]
}
b2_trusted() {
    instalada || { MSG="Primero, Nextcloud instalado (2.2)."; return 1; }
    local s; s=$(web "$N/status.php")
    grep -q '"installed":true' <<<"$s" && return 0
    MSG="$N/status.php dice: $(head -c 120 <<<"$s")"
    grep -q 'Trusted domain' <<<"$s" && TRAMPA="Nextcloud solo responde a los nombres de trusted_domains, con el puerto: nube.localhost:8455."
    return 1
}
b2_https() {
    instalada || return 1
    local r; r=$(web -o /dev/null -w '%{redirect_url}' "$N/")
    MSG="$N/ te manda a: ${r:-ningún sitio}"
    [ "$r" = "$N/login" ] && return 0
    grep -q '^http://' <<<"$r" && TRAMPA="Nextcloud recibe la petición por HTTP (de Nginx) y cree que el navegador también: overwriteprotocol https."
    return 1
}
b2_cli() { instalada || return 1; local v; v=$(occ config:system:get overwrite.cli.url); MSG="overwrite.cli.url = ${v:-sin poner}"; [ "$v" = "$N" ]; }

bloque 2 "Instalar Nextcloud"
check 2.1 "✍️" "La base nube y su usuario: todo, pero solo en nube" b2_bd
check 2.2 "✍️" "Instalado sobre MariaDB, con el usuario nube y el administrador «administracion»" b2_instalado
check 2.3 "✍️" "nube.localhost:8455 es un dominio de confianza" b2_trusted
check 2.4 "✍️" "Detrás de Nginx, todas sus direcciones con https://" b2_https
check 2.5 "✍️" "Su dirección pública, para lo que hace sin navegador" b2_cli
check_pred 2.a "Sin el dominio en trusted_domains, ¿se puede entrar?" no "No: sale «Acceso a través de un dominio no fiable» y /status.php dice «Trusted domain error». Protege de que alguien apunte otro nombre a tu servidor."
cierre_bloque

# ═════════════ Bloque 3 · Apps y ajustes ═════════════
b3_apps() {
    instalada || { MSG="Primero, Nextcloud instalado (bloque 2)."; return 1; }
    local l f=""; l=$(occ app:list --output=json)
    for a in calendar contacts deck spreed; do grep -q "\"enabled\":{[^}]*\"$a\":" <<<"$l" || f="$f $a"; done
    MSG="Faltan:${f:- ninguna}"; [ -z "$f" ]
}
b3_cron() {
    instalada || return 1
    local m t; m=$(occ config:app:get core backgroundjobs_mode); t=$(occ config:app:get core lastcron)
    MSG="Modo: ${m:-ajax} · última pasada: $([ -n "$t" ] && echo "hace $(( $(date +%s) - t )) s" || echo nunca)"
    [ "$m" = cron ] && [ -n "$t" ] && [ $(( $(date +%s) - t )) -lt 86400 ]
}
b3_cache() {
    instalada || return 1
    local c r; c=$(occ config:system:get memcache.local); r=$(occ config:system:get default_phone_region)
    MSG="memcache.local=${c:-ninguna} · default_phone_region=${r:-sin poner}"
    [ "$c" = '\OC\Memcache\APCu' ] && [ "$r" = ES ]
}
b3_idioma() {
    instalada || return 1
    local l c; l=$(occ config:system:get default_language); c=$(occ config:system:get default_locale)
    MSG="default_language=${l:-sin poner} · default_locale=${c:-sin poner}"; [ "$l" = es ] && [ "$c" = es_ES ]
}

bloque 3 "Apps y ajustes"
check 3.1 "✍️" "Una app por necesidad: calendario, contactos, tareas (Deck) y chat (Talk)" b3_apps
check 3.2 "✍️" "Tareas de fondo con cron de verdad, y ya ha pasado una vez" b3_cron
check 3.3 "✍️" "Caché APCu y región del teléfono ES" b3_cache
check 3.4 "✍️" "En español para todos" b3_idioma
check_pred 3.a "¿Funciona occ como root en este contenedor?" sí "Sí, en esta imagen funciona… pero lo que cree (ficheros, configuración) será de root y Apache (www-data) no podrá tocarlo. Por eso siempre -u www-data, como wp en la UD8."
cierre_bloque

# ═════════════ Bloque 4 · Las cuentas del club en Keycloak ═════════════
b4_realm() { kc get realms/cumbres --fields enabled | tr -d ' \n' | grep -q '"enabled":true'; }
b4_es() {
    local j; j=$(kc get realms/cumbres --fields internationalizationEnabled,defaultLocale | tr -d ' \n')
    MSG="$j"; grep -q '"internationalizationEnabled":true' <<<"$j" && grep -q '"defaultLocale":"es"' <<<"$j"
}
b4_grupos() {
    local g; g=$(kc get groups -r cumbres --fields name --format csv --noquotes | sort | paste -sd' ')
    MSG="Grupos: ${g:-ninguno}"; [ "$g" = "guias junta" ]
}
b4_personas() {
    local e u g j f=""
    for e in presidencia:junta:Presidencia tesoreria:junta:Tesoreria guia:guias:Guia; do
        IFS=: read -r n gr pw <<<"$e"
        u=$(id_de users "username=$n"); [ -n "$u" ] || { f="$f $n(no existe)"; continue; }
        j=$(kc get "users/$u" -r cumbres --fields email,emailVerified,enabled | tr -d ' \n')
        grep -q "\"email\":\"$n@cumbres.localhost\",\"emailVerified\":true,\"enabled\":true" <<<"$j" || f="$f $n(correo/verificado/activo)"
        g=$(kc get "users/$u/groups" -r cumbres --fields name --format csv --noquotes | paste -sd,); [ "$g" = "$gr" ] || f="$f $n(grupo:${g:-ninguno})"
        docker compose exec -T sso /opt/keycloak/bin/kcadm.sh config credentials --config /tmp/prueba.config --server http://localhost:8080 \
            --realm cumbres --user "$n" --password "$pw-Cumbres-2026" >/dev/null 2>&1 || f="$f $n(contraseña)"
    done
    MSG="Fallan:${f:- nada}"; [ -z "$f" ]
}
b4_politica() { local p; p=$(kc get realms/cumbres --fields passwordPolicy | tr -d ' \n'); MSG="$p"; grep -q 'length(1[0-9])' <<<"$p"; }

bloque 4 "Las cuentas del club en Keycloak"
check 4.1 "👀" "El realm «cumbres» (creado solo si no existe)" b4_realm
check 4.2 "✍️" "El realm, en español" b4_es
check 4.3 "✍️" "Los grupos junta y guias" b4_grupos
check 4.4 "✍️" "presidencia y tesoreria (junta) y guia (guias), con su correo y su contraseña" b4_personas
check 4.5 "✍️" "Contraseñas de 10 caracteres como mínimo" b4_politica
check_pred 4.a "¿Entra presidencia en la consola de administración de Keycloak?" no "No: es una cuenta del realm cumbres. Administrar Keycloak es cosa del realm master (admin) o de quien tenga los roles de realm-management. Cada uno, lo justo."
cierre_bloque

# ═════════════ Bloque 5 · Conectar Nextcloud con Keycloak ═════════════
b5_cliente() {
    local c j s; c=$(id_de clients clientId=nextcloud); [ -n "$c" ] || { MSG="No existe el cliente nextcloud en el realm cumbres."; return 1; }
    j=$(kc get "clients/$c" -r cumbres | tr -d ' \n'); s=$(kc get "clients/$c/client-secret" -r cumbres | tr -d ' \n')
    MSG="publicClient: $(grep -o '"publicClient":[a-z]*' <<<"$j" | cut -d: -f2) · redirectUris: $(grep -o '"redirectUris":\[[^]]*\]' <<<"$j" | cut -d: -f2-)"
    grep -q '"redirectUris":\[[^]]*\*' <<<"$j" && TRAMPA="Con * Keycloak devolvería el código a cualquier dirección que empiece así. Una sola, exacta (con el puerto)."
    grep -q '"publicClient":false' <<<"$j" && grep -q '"standardFlowEnabled":true' <<<"$j" &&
    grep -q '"redirectUris":\["https://nube.localhost:8455/apps/user_oidc/code"\]' <<<"$j" &&
    grep -q '"value":"Secreto-Nextcloud-Cumbres"' <<<"$s"
}
b5_grupos() {
    local c; c=$(id_de clients clientId=nextcloud); [ -n "$c" ] || return 1
    local j; j=$(kc get "clients/$c/protocol-mappers/models" -r cumbres | tr -d ' \n')
    MSG="Mappers del cliente: $(grep -o '"protocolMapper":"[^"]*"' <<<"$j" | cut -d'"' -f4 | paste -sd' ')"
    grep -q '"protocolMapper":"oidc-group-membership-mapper"' <<<"$j" && grep -q '"claim.name":"groups"' <<<"$j" && grep -q '"full.path":"false"' <<<"$j"
}
b5_confianza() {
    instalada || { MSG="Primero, Nextcloud instalado (bloque 2)."; return 1; }
    local ca l o; ca=$(occ security:certificates | grep -c 'CA de pruebas'); l=$(occ config:system:get allow_local_remote_servers)
    o=$(occ app:list --output=json | grep -c '"enabled":{[^}]*"user_oidc":')
    MSG="CA importada: $([ "$ca" -gt 0 ] && echo sí || echo no) · allow_local_remote_servers=${l:-sin poner} · user_oidc: $([ "$o" -gt 0 ] && echo activa || echo no)"
    [ "$ca" -gt 0 ] && [ "$l" = true ] && [ "$o" -gt 0 ]
}
b5_proveedor() {
    instalada || return 1
    local p; p=$(occ user_oidc:provider keycloak --output=json | tr -d ' \n')
    [ -n "$p" ] && grep -q clientId <<<"$p" || { MSG="No hay un proveedor «keycloak» en Nextcloud."; return 1; }
    MSG="discovery: $(grep -o '"discoveryEndpoint":"[^"]*"' <<<"$p" | cut -d'"' -f4 | sed 's|\\/|/|g')"
    grep -q 'sso.localhost:8455\\/realms\\/cumbres\\/.well-known\\/openid-configuration' <<<"$p" &&
    grep -q '"clientId":"nextcloud"' <<<"$p" && grep -qi '"mappingUid":"preferred_username"' <<<"$p" &&
    grep -q '"groupProvisioning":true' <<<"$p" && grep -qi '"mappingGroups":"groups"' <<<"$p"
}

bloque 5 "Conectar Nextcloud con Keycloak"
check 5.1 "✍️" "Keycloak: el cliente nextcloud, confidencial y con una dirección de vuelta exacta" b5_cliente
check 5.2 "✍️" "…y el token lleva los grupos" b5_grupos
check 5.3 "✍️" "Nextcloud se fía de la CA de pruebas, puede llamar a sso.localhost y tiene user_oidc" b5_confianza
check 5.4 "✍️" "Nextcloud: el proveedor keycloak, con el usuario y los grupos de Keycloak" b5_proveedor
check_pred 5.a "¿Llega la contraseña de presidencia a Nextcloud?" no "No: se escribe en la página de Keycloak. Nextcloud solo recibe un código y lo cambia por un token firmado que dice quién es. Por eso una sola cuenta para todo es más segura."
cierre_bloque

# ═════════════ Bloque 6 · Integrador: un solo login ═════════════
entrar() {   # $1 usuario $2 contraseña → «usuario grupos» si entra
    local pid; pid=$(occ user_oidc:provider --output=json | grep -o '"id":[0-9]*' | head -n1 | cut -d: -f2)
    docker compose exec -T cliente sh -s "$1" "$2" "${pid:-1}" 2>/dev/null <<'SSO'
U=$1; J=/tmp/tarro-$U-$$; rm -f $J
c() { curl -s --max-time 30 --cacert /lab/ca.crt -c $J -b $J "$@"; }
a=$(c -L https://nube.localhost:8455/apps/user_oidc/login/$3 | grep -o 'id="kc-form-login"[^>]*action="[^"]*"' |
    sed 's/.*action="//; s/"$//; s/&amp;/\&/g')
[ -n "$a" ] || { echo "SIN-FORMULARIO"; exit 1; }
r=$(c -L --data-urlencode "username=$U" --data-urlencode "password=$2" "$a")
if echo "$r" | grep -q 'id="input-error'; then echo "RECHAZADO: $(echo "$r" | grep -o 'id="input-error[^>]*>[^<]*' | sed 's/.*>//' | head -n1)"; exit 1; fi
c -H 'OCS-APIRequest: true' 'https://nube.localhost:8455/ocs/v2.php/cloud/user?format=json' | jq -r '"\(.ocs.data.id) \(.ocs.data.groups|join(","))"'
SSO
}
b6_entra() {  # $1 usuario $2 contraseña $3 grupo
    local r; r=$(entrar "$1" "$2" | tr -d '\r' | tail -n1)
    MSG="$1 → ${r:-no ha llegado a Nextcloud}"
    [ "$r" = "SIN-FORMULARIO" ] && MSG="Nextcloud no ha llevado a la página de Keycloak (¿bloque 5?). ./bateria.sh logs"
    [ "$r" = "$1 $3" ]
}
b6_mal() {
    local r; r=$(entrar presidencia Contrasena-Mala-2026 | tr -d '\r' | tail -n1)
    MSG="Con una contraseña mala: ${r:-?}"
    grep -q '^RECHAZADO' <<<"$r"
}

bloque 6 "Integrador: un solo login"
check 6.1 "✍️" "presidencia entra en Nextcloud con Keycloak y llega con su grupo (junta)" b6_entra presidencia Presidencia-Cumbres-2026 junta
check 6.2 "✍️" "guia entra igual y llega con el suyo (guias)" b6_entra guia Guia-Cumbres-2026 guias
check 6.3 "✍️" "Con una contraseña mala, Keycloak no deja pasar" b6_mal
cierre_bloque

echo
if [ -n "$SOLO" ]; then echo "${B}Bloque $SOLO: $ok de $total${X}"
else
    echo "${B}Resultado: $ok de $total${X}  ${G}(los 👀 son ejemplos ya resueltos)${X}"
    [ "$ok" -lt "$total" ] && echo "${G}Para ver un bloque con más detalle: ./bateria.sh comprobar N · Pistas: «🆘 ¿Atascado?» en la página de la batería.${X}"
fi
[ "$ok" -eq "$total" ]
