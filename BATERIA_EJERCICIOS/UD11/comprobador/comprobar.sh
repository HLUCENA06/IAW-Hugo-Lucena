#!/usr/bin/env bash
# Comprobador de la batería UD11 (la web del Club Las Cumbres, en contenedores). ./bateria.sh comprobar [N]
# Bloques 1 y 2: el banco de pruebas (http://localhost:8098) con tu tema y tu plugin montados.
# Bloque 3: construye TU Dockerfile etapa a etapa (imágenes de prueba que borra al acabar).
# Bloques 4 a 6: TU web en marcha (./bateria.sh construir → http://localhost:8099). El 5 y el 6 la paran y la vuelven a
# arrancar para ver qué sobrevive. No da la solución: dice qué falla, qué ha salido y por qué suele ser.
set -u
cd "$(dirname "$0")/.."
SOLO=${1:-}
V=$'\e[32m'; R=$'\e[31m'; A=$'\e[33m'; G=$'\e[90m'; X=$'\e[0m'; B=$'\e[1m'
TMP=$(mktemp -d); trap 'rm -rf "$TMP"' EXIT
VERDE='#2e7d32'; SALIDA='Pico Veleta, 14/3'

banco() { docker compose -f banco/compose.yaml "$@"; }
web()   { docker compose --project-directory web-cumbres "$@"; }
bwp()   { banco run --rm -T cli wp "$@" 2>/dev/null | tr -d '\r'; return "${PIPESTATUS[0]}"; }
wwp()   { web exec -T app wp "$@" 2>/dev/null | tr -d '\r'; return "${PIPESTATUS[0]}"; }
# Pedir una dirección como el navegador, desde dentro del contenedor de Nginx (busybox wget), con el nombre de fuera
pedir() { docker exec "$1" wget -q -O - --header "Host: localhost:$2" "http://127.0.0.1$3" 2>/dev/null | tr -d '\r'; }
codigo() { docker exec "$1" wget -S -q -O /dev/null --header "Host: localhost:$2" "http://127.0.0.1$3" 2>&1 | grep -o 'HTTP/1.[01] [0-9]*' | tail -1 | cut -d' ' -f2; }
cbanco() { banco ps -q web 2>/dev/null; }
cweb()   { web ps -q "${1:-web}" 2>/dev/null; }
env_de() { sed -n "s/^$1=//p" web-cumbres/.env 2>/dev/null | tail -1 | tr -d '\r"'"'"; }

ok=0; total=0; bok=0; btot=0; primero_dado=0; MSG=""; TRAMPA=""
declare -A EMPEZAR=(
  [1.2]="En la cabecera de style.css, la línea «Template: <carpeta del padre>» (apartado 4.1 de la UD11)."
  [1.3]="Como el functions.php del laboratorio: add_action( 'wp_enqueue_scripts', … wp_enqueue_style( … get_stylesheet_uri() … ) ) (apartado 4.2)."
  [1.4]="En theme.json, settings › custom › cumbres › verde: el color. WordPress lo convierte en la variable --wp--custom--cumbres--verde (apartado 4.3)."
  [1.5]="El párrafo del club dentro del grupo, y la clase cumbres-pie en los dos sitios: el comentario wp:group y el <div> (apartado 4.4)."
  [2.2]="register_rest_route( 'cumbres/v1', '/estado', array( 'methods' => 'GET', 'permission_callback' => …, 'callback' => … ) ) dentro de rest_api_init (apartado 5)."
  [2.3]="El callback devuelve new WP_REST_Response( array( 'estado' => …, 'version' => cumbres_version(), 'proxima' => cumbres_proxima() ), 200 )."
  [2.4]="Como [cumbres_version], el 👀 de arriba: add_shortcode( 'proxima_salida', function () { … return '<p class=\"cumbres-salida\">…</p>'; } )."
  [3.2]="Los pasos 1 a 3 del comentario de la etapa app: un RUN con apk y docker-php-ext-install, y COPY --from=<imagen> para WordPress y wp (apartado 7.1)."
  [3.3]="COPY --from=revisar …, el RUN de wp-config.php y uploads, WORKDIR, USER y HEALTHCHECK (apartados 7.1 y 7.5)."
  [3.4]="FROM nginx:… AS web, COPY de nginx/web.conf, COPY --from=app /var/www/web/ /var/www/web/ y su HEALTHCHECK (apartado 7.3)."
  [3.5]="De lo que menos cambia a lo que más: extensiones → WordPress → configuración → lo nuestro → la versión (apartado 7.2)."
  [3.6]="ARG VERSION=0.0.0, ENV WEB_VERSION=\${VERSION} y LABEL org.opencontainers.image.version=\"\${VERSION}\", al final de la etapa app (apartado 7.4)."
  [4.1]="cp web-cumbres/.env.ejemplo web-cumbres/.env y cambia las dos contraseñas; «.env» en .gitignore y en .dockerignore (apartado 8)."
  [4.2]="Los servicios app y web de compose.yaml (apartado 9), y después ./bateria.sh construir."
  [4.4]="db y app solo en la red interna (internal: true); web, en las dos; y el único «ports», el de web (apartado 9)."
  [5.1]="El volumen subidas también en web, montado en /var/www/web/wp-content/uploads (solo lectura) (apartado 9)."
  [5.2]="Un location ~* ^/wp-content/uploads/.*\\.php$ { deny all; } en nginx/web.conf. Ojo con el orden (apartado 9)."
  [6.1]="deploy: resources: limits: memory: … en app (256m) y en web (64m) (apartado 12)."
  [6.2]="pm.max_children = (límite de app − 64) / 40, hacia abajo, en php/www.conf. Y ./bateria.sh construir (va dentro de la imagen) (apartado 12)."
  [6.3]="Lo prueba el comprobador con VERSION=1.0.1-prueba: si el 3.6 y el compose usan \${VERSION}, sale solo (apartados 10 y 11)."
)

bloque() { cierre_bloque; ACTUAL=$1; if [ -z "$SOLO" ] || [ "$SOLO" = "$1" ]; then echo; echo "${B}Bloque $1 · $2${X}"; fi; }
cierre_bloque() {
    if [ -n "${ACTUAL:-}" ] && { [ -z "$SOLO" ] || [ "$SOLO" = "$ACTUAL" ]; }; then echo "  ${G}— bloque $ACTUAL: $bok de $btot${X}"; fi
    bok=0; btot=0; ACTUAL=""
}
toca() { [ -z "$SOLO" ] || [ "$SOLO" = "$1" ]; }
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

# ═════════════ Bloque 1 · El tema hijo (en el banco) ═════════════
B1=""; PORTADA=""
preparar_banco() {
    [ -n "$(cbanco)" ] || { B1="no"; return; }
    B1="si"
    ACT=$(banco run --rm -T cli wp theme activate cumbres-hijo 2>&1 | grep -v '^ *Container' | sed -e 's/<[^>]*>//g' | tr -d '\r' | head -n2)
    bwp plugin activate cumbres-salidas >/dev/null
    bwp option update cumbres_proxima "$SALIDA" >/dev/null
    PORTADA=$(pedir "$(cbanco)" 8098 /)
}
b1_banco() {
    [ "$B1" = si ] || { MSG="El banco no está en marcha: ./bateria.sh arrancar"; return 1; }
    local c; c=$(codigo "$(cbanco)" 8098 /); MSG="La portada del banco: ${c:-sin respuesta}"; [ "$c" = 200 ]
}
b1_hijo() {
    [ "$B1" = si ] || return 1
    local h p; h=$(bwp option get stylesheet); p=$(bwp theme get cumbres-hijo --field=template)
    MSG="Tema activo: ${h:-?} (padre: ${p:-?})"
    [ "$h" = cumbres-hijo ] && [ "$p" = twentytwentyfive ] && return 0
    grep -q 'Template is missing' <<<"$ACT" && { MSG="WordPress dice: «Template is missing»"; TRAMPA="Sin la línea Template, WordPress no sabe que es un hijo: lo trata como un tema entero, y le faltan las plantillas."; }
    grep -qi 'parent theme' <<<"$ACT" && MSG="WordPress dice: $ACT"
    return 1
}
b1_css() {
    [ "$B1" = si ] || return 1
    grep -q 'themes/cumbres-hijo/style.css' <<<"$PORTADA" && return 0
    MSG="La portada no carga themes/cumbres-hijo/style.css."; return 1
}
b1_verde() {
    [ "$B1" = si ] || return 1
    grep -qi -- "--wp--custom--cumbres--verde: *$VERDE" <<<"$PORTADA" && return 0
    if ! banco run --rm -T cli php -r 'json_decode(file_get_contents("/var/www/html/wp-content/themes/cumbres-hijo/theme.json")); exit(json_last_error() ? 1 : 0);' >/dev/null 2>&1; then
        MSG="theme.json no es un JSON válido: WordPress lo ignora entero."; TRAMPA="Una coma de más (o de menos) antes de } o ]."; return 1; fi
    local v; v=$(grep -o -- '--wp--custom--cumbres--verde:[^;]*' <<<"$PORTADA" | head -1)
    MSG="La variable del verde: ${v:-no está en la página}"; return 1
}
b1_pie() {
    [ "$B1" = si ] || return 1
    local f=""
    grep -q 'cumbres-pie' <<<"$PORTADA" || f="$f la-clase-cumbres-pie"
    grep -q 'Club de Montaña Las Cumbres' <<<"$PORTADA" || f="$f el-nombre-del-club"
    grep -q 'mailto:info@cumbres.example' <<<"$PORTADA" || f="$f el-enlace-del-correo"
    MSG="Falta en la portada:${f:- nada}"; [ -z "$f" ]
}

bloque 1 "El tema hijo (en el banco)"
toca 1 || toca 2 && preparar_banco
check 1.1 "👀" "El banco de pruebas responde (http://localhost:8098)" b1_banco
check 1.2 "✍️" "cumbres-hijo, activo y HIJO de twentytwentyfive" b1_hijo
check 1.3 "✍️" "…y carga su style.css" b1_css
check 1.4 "✍️" "El verde del club (#2e7d32), desde theme.json" b1_verde
check 1.5 "✍️" "El pie del club, con su clase, su nombre y su correo" b1_pie
check_pred 1.a "¿Conservas tu pie al actualizar el padre?" sí "Sí: lo tuyo está en la carpeta del HIJO, y la actualización solo cambia la del padre. Para eso existe el tema hijo."
cierre_bloque

# ═════════════ Bloque 2 · El plugin del club (en el banco) ═════════════
ESTADO=""
b2_activo() { [ "$B1" = si ] || { MSG="El banco no está en marcha: ./bateria.sh arrancar"; return 1; }; bwp plugin is-active cumbres-salidas; }
b2_ruta() {
    [ "$B1" = si ] || return 1
    local c; c=$(codigo "$(cbanco)" 8098 /wp-json/cumbres/v1/estado); ESTADO=$(pedir "$(cbanco)" 8098 /wp-json/cumbres/v1/estado | tr -d '\\')
    MSG="GET /wp-json/cumbres/v1/estado → ${c:-sin respuesta} ${ESTADO:0:120}"
    [ "$c" = 404 ] && TRAMPA="404 con rest_no_route: la ruta no está registrada (¿dentro de rest_api_init? ¿'cumbres/v1' y '/estado'?)."
    [ "$c" = 401 ] && TRAMPA="401: falta 'permission_callback' => '__return_true' (es pública)."
    [ "$c" = 200 ] && grep -q '"estado":"ok"' <<<"$ESTADO"
}
b2_datos() {
    [ -n "$ESTADO" ] || return 1
    local f=""
    grep -q '"version":"banco"' <<<"$ESTADO" || f="$f version(tiene-que-ser-la-del-entorno:banco)"
    grep -q "\"proxima\":\"$SALIDA\"" <<<"$ESTADO" || f="$f proxima"
    MSG="Falla:${f:- nada} · ha dicho ${ESTADO:0:140}"; [ -z "$f" ]
}
b2_atajo() {
    [ "$B1" = si ] || return 1
    local p v; p=$(pedir "$(cbanco)" 8098 /)
    grep -q "cumbres-salida\">Próxima salida: $SALIDA<" <<<"$p" || {
        MSG="En la portada no está <p class=\"cumbres-salida\">Próxima salida: $SALIDA</p>."
        grep -q '\[proxima_salida\]' <<<"$p" && MSG="En la portada sale «[proxima_salida]» tal cual: WordPress no conoce ese shortcode."
        grep -q 'proxima_salida' web-cumbres/wp-content/themes/cumbres-hijo/parts/footer.html || MSG="$MSG Y el pie (1.5) no tiene el shortcode."
        return 1; }
    bwp option update cumbres_proxima "" >/dev/null; v=$(pedir "$(cbanco)" 8098 /); bwp option update cumbres_proxima "$SALIDA" >/dev/null
    grep -q 'Próxima salida: por decidir' <<<"$v" && return 0
    MSG="Con la opción vacía no sale «Próxima salida: por decidir»."; return 1
}

bloque 2 "El plugin del club (en el banco)"
check 2.1 "👀" "cumbres-salidas, activo" b2_activo
check 2.2 "✍️" "GET /wp-json/cumbres/v1/estado responde 200 y «ok»" b2_ruta
check 2.3 "✍️" "…con la versión (del entorno) y la próxima salida (de la opción)" b2_datos
check 2.4 "✍️" "[proxima_salida] en el pie: la salida, o «por decidir» si no hay" b2_atajo
check_pred 2.a "¿Responde la ruta con el plugin desactivado?" no "No: un plugin desactivado no se carga, así que su register_rest_route no se ejecuta y la ruta no existe (404, rest_no_route)."
cierre_bloque

# ═════════════ Bloque 3 · El Dockerfile, etapa a etapa ═════════════
construir() {    # construir ETAPA [VERSION] → imagen cumbres-prueba-ETAPA
    docker build --target "$1" --build-arg VERSION="${2:-0.0.0}" -t "cumbres-prueba-$1" web-cumbres >"$TMP/$1.log" 2>&1 && return 0
    MSG="La etapa $1 no se construye: $(grep -E 'ERROR|error|Parse error' "$TMP/$1.log" | grep -v '^#[0-9]* \[' | head -n2 | cut -c1-200 | tr '\n' ' ')"
    grep -q 'Parse error' "$TMP/$1.log" && TRAMPA="Un error de sintaxis en un .php: la etapa revisar para la construcción. Para eso está."
    grep -q 'target stage "web" could not be found\|target stage "app" could not be found' "$TMP/$1.log" && MSG="No hay etapa «$1» (FROM … AS $1)."
    return 1
}
dentro() { docker run --rm --entrypoint sh "cumbres-prueba-$1" -c "$2" 2>&1; }
insp()   { docker image inspect -f "$2" "cumbres-prueba-$1" 2>/dev/null; }
b3_revisar() { construir revisar; }
b3_app() {
    construir app 9.9.9 || return 1; APP=si
    local r; r=$(dentro app 'f=""; test -f /var/www/web/wp-load.php || f="$f WordPress"; wp --version >/dev/null 2>&1 || f="$f wp"; php -m | grep -qx mysqli || f="$f mysqli"; php -m | grep -qx gd || f="$f gd"; echo "$f"')
    MSG="Falta en la imagen:${r:- nada}"; [ -z "$r" ]
}
b3_nuestro() {
    [ "${APP:-}" = si ] || { MSG="Primero, el 3.2."; return 1; }
    local r u h; r=$(dentro app 'f=""; cd /var/www/web 2>/dev/null || { echo " WordPress-en-/var/www/web"; exit; }; test -f wp-content/themes/cumbres-hijo/style.css || f="$f el-tema"; test -f wp-content/plugins/cumbres-salidas/cumbres-salidas.php || f="$f el-plugin"; test -f wp-config.php || f="$f wp-config.php"; [ "$(stat -c %U wp-content/uploads 2>/dev/null)" = www-data ] || f="$f uploads-de-www-data"; echo "$f"')
    u=$(insp app '{{.Config.User}}'); h=$(insp app '{{if .Config.Healthcheck}}{{.Config.Healthcheck.Test}}{{end}}')
    [ "$u" = www-data ] || r="$r usuario(${u:-root})"; [ -n "$h" ] || r="$r HEALTHCHECK"
    MSG="Falta:${r:- nada}"
    [ -z "$u" ] && TRAMPA="Sin USER, PHP corre como root: si alguien se cuela por WordPress, es root dentro del contenedor."
    [ -z "$r" ]
}
b3_web() {
    [ "${APP:-}" = si ] || { MSG="Primero, el 3.2."; return 1; }
    construir web 9.9.9 || return 1
    local r h; r=$(dentro web 'f=""; grep -q "fastcgi_pass *app:9000" /etc/nginx/conf.d/default.conf || f="$f web.conf"; test -f /var/www/web/wp-content/themes/cumbres-hijo/style.css || f="$f los-ficheros-de-app"; echo "$f"')
    h=$(insp web '{{if .Config.Healthcheck}}{{.Config.Healthcheck.Test}}{{end}}'); [ -n "$h" ] || r="$r HEALTHCHECK"
    grep -q 'localhost' <<<"$h" && { r="$r HEALTHCHECK-con-localhost"; TRAMPA="wget va a localhost por IPv6 (::1) y Nginx solo escucha en IPv4: usa 127.0.0.1."; }
    MSG="Falta:${r:- nada}"; [ -z "$r" ]
}
b3_capas() {
    local d=web-cumbres/Dockerfile e w n v
    e=$(grep -n 'docker-php-ext-install' $d | head -1 | cut -d: -f1); w=$(grep -n 'COPY --from=wordpress:[0-9]' $d | head -1 | cut -d: -f1)
    n=$(grep -nE '^COPY .*wp-content' $d | grep -v 'AS revisar' | sed -n 2p | cut -d: -f1); v=$(grep -n '^ARG VERSION' $d | head -1 | cut -d: -f1)
    [ -n "$e" ] && [ -n "$w" ] && [ -n "$n" ] && [ -n "$v" ] || { MSG="Faltan pasos de la etapa app (extensiones, WordPress, lo nuestro o la versión)."; return 1; }
    MSG="Líneas: extensiones $e · WordPress $w · lo nuestro $n · versión $v"
    [ "$e" -lt "$w" ] && [ "$w" -lt "$n" ] && [ "$n" -lt "$v" ] && return 0
    [ "$n" -lt "$e" ] && TRAMPA="Lo nuestro arriba: cada vez que cambies el pie, Docker vuelve a compilar mysqli y gd (un minuto) en vez de usar la caché."
    return 1
}
b3_version() {
    [ "${APP:-}" = si ] || { MSG="Primero, el 3.2."; return 1; }
    local l e; l=$(insp app '{{index .Config.Labels "org.opencontainers.image.version"}}'); e=$(insp app '{{range .Config.Env}}{{println .}}{{end}}' | sed -n 's/^WEB_VERSION=//p')
    MSG="Construida con VERSION=9.9.9 → etiqueta: ${l:-ninguna} · WEB_VERSION: ${e:-no está}"
    [ "$l" = 9.9.9 ] && [ "$e" = 9.9.9 ]
}

bloque 3 "El Dockerfile, etapa a etapa"
APP=""
check 3.1 "👀" "La etapa revisar: php -l de lo nuestro" b3_revisar
check 3.2 "✍️" "La etapa app: WordPress, wp, mysqli y gd" b3_app
check 3.3 "✍️" "…con lo nuestro dentro, sin root y con su HEALTHCHECK" b3_nuestro
check 3.4 "✍️" "La etapa web: Nginx con los ficheros de la misma versión" b3_web
check 3.5 "✍️" "Las capas, de lo que menos cambia a lo que más" b3_capas
check 3.6 "✍️" "La versión: de --build-arg a la etiqueta y a WEB_VERSION" b3_version
check_pred 3.a "Si cambias solo el pie, ¿se recompilan mysqli y gd?" no "No: Docker reutiliza (caché) todas las capas hasta la primera que cambia. Si lo nuestro va DESPUÉS de las extensiones, solo se rehace de ahí para abajo."
cierre_bloque
toca 3 && docker image rm -f cumbres-prueba-revisar cumbres-prueba-app cumbres-prueba-web >/dev/null 2>&1

# ═════════════ Bloque 4 · compose.yaml y los secretos ═════════════
estado_de() { web ps -a --format '{{.Service}} {{.State}} {{if .Health}}{{.Health}}{{else}}-{{end}} {{.ExitCode}}' 2>/dev/null | awk -v s="$1" '$1==s{print $2, $3, $4}'; }
b4_secretos() {
    [ -f web-cumbres/.env ] || { MSG="No hay web-cumbres/.env."; return 1; }
    local f="" c a; c=$(env_de BD_CLAVE); a=$(env_de WEB_ADMIN_CLAVE)
    { [ -z "$c" ] || [ "$c" = cambia-esta-clave ]; } && f="$f BD_CLAVE-sin-cambiar"
    { [ -z "$a" ] || [ "$a" = cambia-esta-tambien ]; } && f="$f WEB_ADMIN_CLAVE-sin-cambiar"
    grep -qxE '/?\.env' web-cumbres/.gitignore || f="$f .env-no-está-en-.gitignore"
    grep -qxE '/?\.env' web-cumbres/.dockerignore || f="$f .env-no-está-en-.dockerignore"
    [ -n "$c" ] && grep -qF -- "$c" web-cumbres/compose.yaml && { f="$f la-contraseña-escrita-en-compose.yaml"; TRAMPA="compose.yaml va a Git: las contraseñas, solo en .env, y en compose.yaml \${BD_CLAVE}."; }
    MSG="Falla:${f:- nada}"; [ -z "$f" ]
}
b4_marcha() {
    local s f=""; s=$(web ps -a -q 2>/dev/null)
    [ -n "$s" ] || { MSG="Tu web no está en marcha: ./bateria.sh construir"; return 1; }
    [ "$(estado_de db)" = "running healthy 0" ] || f="$f db($(estado_de db))"
    [ "$(estado_de instalar)" = "exited - 0" ] || f="$f instalar($(estado_de instalar))"
    [ "$(estado_de app)" = "running healthy 0" ] || f="$f app($(estado_de app))"
    [ "$(estado_de web)" = "running healthy 0" ] || f="$f web($(estado_de web))"
    MSG="Falla:${f:- nada}"
    grep -q 'instalar(exited' <<<"$f" && MSG="$MSG · ./bateria.sh logs (lo que dice instalar)"
    [ -z "$f" ]
}
b4_portada() {
    [ -n "$(cweb)" ] || return 1
    local p e v f=""; p=$(pedir "$(cweb)" 8099 /); e=$(pedir "$(cweb)" 8099 /wp-json/cumbres/v1/estado); v=$(env_de VERSION)
    grep -q 'cumbres-pie' <<<"$p" || f="$f el-pie-del-club"
    grep -q "\"version\":\"$v\"" <<<"$e" || f="$f la-versión(.env: $v · estado: ${e:0:80})"
    MSG="Falla:${f:- nada}"; [ -z "$f" ]
}
redes() { docker inspect -f '{{range $k, $v := .NetworkSettings.Networks}}{{$k}} {{end}}' "$1" 2>/dev/null | tr ' ' '\n' | sed 's/^iaw-bateria-ud11_//' | grep . | sort | paste -sd+; }
puertos() { docker inspect -f '{{range $p, $b := .HostConfig.PortBindings}}{{if $b}}{{$p}} {{end}}{{end}}' "$1" 2>/dev/null | xargs; }
b4_redes() {
    [ -n "$(cweb)" ] || return 1
    local f="" i; i=$(docker network inspect -f '{{.Internal}}' iaw-bateria-ud11_interna 2>/dev/null)
    [ "$i" = true ] || f="$f la-red-interna-con-salida-a-internet"
    [ "$(redes "$(cweb db)")" = interna ] || f="$f db($(redes "$(cweb db)"))"
    [ "$(redes "$(cweb app)")" = interna ] || f="$f app($(redes "$(cweb app)"))"
    [ "$(redes "$(cweb web)")" = frontal+interna ] || f="$f web($(redes "$(cweb web)"))"
    [ -z "$(puertos "$(cweb db)")$(puertos "$(cweb app)")" ] || { f="$f puertos-de-más"; TRAMPA="Solo web publica un puerto: la base y PHP-FPM, si se ven desde fuera, son una puerta más."; }
    MSG="Falla:${f:- nada}"; [ -z "$f" ]
}

bloque 4 "compose.yaml y los secretos"
check 4.1 "✍️" "Las contraseñas, solo en .env: cambiadas y fuera de Git, de la imagen y de compose.yaml" b4_secretos
check 4.2 "✍️" "Todo en marcha: db y app sanos, instalar «Exited (0)», web sano" b4_marcha
check 4.3 "✍️" "http://localhost:8099: la web del club, con la versión de .env" b4_portada
check 4.4 "✍️" "Las redes: la base y PHP solo en la interna (sin salida); web, la única puerta" b4_redes
check_pred 4.a "¿Funciona si cambias BD_CLAVE con el volumen ya creado?" no "No: MariaDB solo lee MARIADB_PASSWORD la PRIMERA vez, con el volumen vacío. Después, la contraseña está DENTRO de la base: instalar y app usan la nueva y no entran («Error establishing a database connection»)."
cierre_bloque

# ═════════════ Bloque 5 · Lo que sobrevive: los volúmenes ═════════════
FOTO=""; FOTOID=""
b5_foto() {
    [ -n "$(cweb)" ] || { MSG="Tu web no está en marcha: ./bateria.sh construir"; return 1; }
    FOTOID=$(web exec -T app sh -c 'php -r "\$i=imagecreatetruecolor(40,30); imagefill(\$i,0,0,imagecolorallocate(\$i,46,125,50)); imagepng(\$i,\"/tmp/cima.png\");" && wp media import /tmp/cima.png --title="Prueba del comprobador" --porcelain' 2>/dev/null | tr -d '\r' | tail -1)
    [ -n "$FOTOID" ] || { MSG="No he podido subir una foto con wp media import (¿gd en la imagen? ¿uploads de www-data?)."; return 1; }
    FOTO=$(wwp eval "echo wp_parse_url(wp_get_attachment_url($FOTOID), PHP_URL_PATH);")
    local c; c=$(codigo "$(cweb)" 8099 "$FOTO"); MSG="Subida una foto: $FOTO → ${c:-sin respuesta}"
    [ "$c" = 404 ] && TRAMPA="La foto está en el volumen de app, pero Nginx (web) no la ve: web también necesita el volumen subidas."
    [ "$c" = 200 ]
}
b5_php() {
    [ -n "$(cweb)" ] || return 1
    web exec -T app sh -c 'echo "<?php echo \"ejecutado\";" > wp-content/uploads/prueba-comprobador.php' 2>/dev/null
    local c b; c=$(codigo "$(cweb)" 8099 /wp-content/uploads/prueba-comprobador.php); b=$(pedir "$(cweb)" 8099 /wp-content/uploads/prueba-comprobador.php)
    web exec -T app rm -f wp-content/uploads/prueba-comprobador.php 2>/dev/null
    MSG="Un .php dentro de uploads → ${c:-sin respuesta}"
    [ "$b" = ejecutado ] && { MSG="$MSG: SE EJECUTA."; TRAMPA="Si la regla va DESPUÉS de la de PHP, Nginx usa la de PHP (la primera expresión regular que encaja) y lo ejecuta."; }
    [ "$c" = 403 ]
}
b5_sobrevive() {
    [ -n "$(cweb)" ] && [ -n "$FOTOID" ] || { MSG="Primero, el 5.1."; return 1; }
    local id t c; id=$(wwp post create --post_title="Salida de prueba del comprobador" --post_status=publish --porcelain)
    web down >/dev/null 2>&1; web up -d --wait --wait-timeout 180 >/dev/null 2>&1
    t=$(wwp post get "$id" --field=post_title); c=$(codigo "$(cweb)" 8099 "$FOTO")
    MSG="Después de down y up: la entrada → ${t:-no está} · la foto → ${c:-sin respuesta}"
    wwp post delete "$id" --force >/dev/null; wwp post delete "$FOTOID" --force >/dev/null
    [ "$t" = "Salida de prueba del comprobador" ] && [ "$c" = 200 ]
}

bloque 5 "Lo que sobrevive: los volúmenes"
check 5.1 "✍️" "Una foto subida en app se ve por web (el volumen subidas en los dos)" b5_foto
check 5.2 "✍️" "Un .php subido a uploads no se ejecuta (403)" b5_php
check 5.3 "✍️" "Las entradas y las fotos sobreviven a down y up" b5_sobrevive
check_pred 5.a "¿Sigue la foto después de down (sin -v) y up?" sí "Sí: down borra los CONTENEDORES, no los volúmenes. Con -v sí se borrarían: los datos de verdad no se tocan con -v."
cierre_bloque

# ═════════════ Bloque 6 · Memoria y una versión nueva ═════════════
mb() { echo $(( $(docker inspect -f '{{.HostConfig.Memory}}' "$1" 2>/dev/null || echo 0) / 1048576 )); }
b6_limites() {
    [ -n "$(cweb)" ] || { MSG="Tu web no está en marcha: ./bateria.sh construir"; return 1; }
    local d a w; d=$(mb "$(cweb db)"); a=$(mb "$(cweb app)"); w=$(mb "$(cweb web)")
    MSG="Límites: db ${d} MB · app ${a} MB · web ${w} MB (0 = sin límite)"
    [ "$d" -gt 0 ] && [ "$a" -gt 0 ] && [ "$w" -gt 0 ]
}
b6_hijos() {
    [ -n "$(cweb)" ] || return 1
    local a e r; a=$(mb "$(cweb app)"); [ "$a" -gt 64 ] || { MSG="app no tiene límite de memoria (6.1)."; return 1; }
    e=$(( (a - 64) / 40 ))
    r=$(web exec -T -u root app php-fpm -tt 2>&1 | grep -o 'pm.max_children = [0-9]*' | tail -1 | grep -o '[0-9]*$')
    MSG="app tiene $a MB → (${a} − 64) / 40 = $e procesos · PHP-FPM usa: ${r:-?}"
    [ "$r" = "$e" ] && return 0
    [ "$(sed -n 's/^pm.max_children *= *//p' web-cumbres/php/www.conf | tr -d ' \r')" = "$e" ] && TRAMPA="php/www.conf ya está bien, pero va DENTRO de la imagen: ./bateria.sh construir."
    [ -n "$r" ] && [ "$r" -gt "$e" ] 2>/dev/null && TRAMPA="${TRAMPA:-Con más procesos de los que caben, una tarde con muchas visitas Docker mata app por memoria (OOMKilled).}"
    return 1
}
b6_version() {
    [ -n "$(cweb)" ] || return 1
    local n=1.0.1-prueba id e i p v; v=$(env_de VERSION)
    id=$(wwp post create --post_title="Antes de la versión nueva" --post_status=publish --porcelain)
    VERSION=$n web up -d --build --wait --wait-timeout 240 >"$TMP/v.log" 2>&1
    e=$(pedir "$(cweb)" 8099 /wp-json/cumbres/v1/estado)
    i=$(docker image ls -q "cumbres-app:$n")$(docker image ls -q "cumbres-web:$n" | head -c3)
    p=$(wwp post get "$id" --field=post_title)
    MSG="Con VERSION=$n: estado → ${e:0:90} · imágenes :$n → $([ -n "$i" ] && echo sí || echo no) · la entrada de antes → ${p:-no está}"
    wwp post delete "$id" --force >/dev/null
    web up -d --wait --wait-timeout 180 >/dev/null 2>&1                     # vuelve a la versión de .env
    docker image rm "cumbres-app:$n" "cumbres-web:$n" >/dev/null 2>&1
    grep -q "\"version\":\"$n\"" <<<"$e" && [ -n "$i" ] && [ "$p" = "Antes de la versión nueva" ]
}

bloque 6 "Memoria y una versión nueva"
check 6.1 "✍️" "Cada servicio con su límite de memoria" b6_limites
check 6.2 "✍️" "pm.max_children, calculado con el límite de app (y dentro de la imagen)" b6_hijos
check 6.3 "✍️" "Una versión nueva: imágenes nuevas, la web dice la versión y no se pierde nada" b6_version
cierre_bloque

echo
if [ -n "$SOLO" ]; then echo "${B}Bloque $SOLO: $ok de $total${X}"
else
    echo "${B}Resultado: $ok de $total${X}  ${G}(los 👀 son ejemplos ya resueltos)${X}"
    [ "$ok" -lt "$total" ] && echo "${G}Para ver un bloque con más detalle: ./bateria.sh comprobar N · Pistas: «🆘 ¿Atascado?» en la página de la batería.${X}"
fi
[ "$ok" -eq "$total" ]
