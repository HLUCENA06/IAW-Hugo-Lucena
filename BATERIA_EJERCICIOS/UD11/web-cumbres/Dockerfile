# syntax=docker/dockerfile:1
# La web del Club Las Cumbres: WordPress con su tema hijo y su plugin, en DOS imágenes desde UN Dockerfile.
#   revisar (php -l de lo nuestro) ──▶ app (PHP-FPM + WordPress + lo nuestro) ──▶ web (Nginx + los mismos ficheros)
# Se construye con «./bateria.sh construir» (docker compose up -d --build). compose.yaml dice qué etapa es cada servicio.

# ── Etapa 1 · revisar (👀 3.1): si un .php nuestro tiene un error de sintaxis, la construcción se para aquí ──────────
FROM php:8.3.36-cli-alpine AS revisar
WORKDIR /codigo
COPY wp-content/ wp-content/
RUN find wp-content -name '*.php' -print0 | xargs -0 -n1 php -l

# ── Etapa 2 · app (✍️ 3.2 y 3.3): PHP-FPM con WordPress ────────────────────────────────────────────────────────────
FROM php:8.3.36-fpm-alpine AS app
# ✍️ 3.2 · De lo que menos cambia a lo que más (apartado 7.2 de la UD11):
#   1) Las extensiones mysqli y gd (gd con jpeg, webp y freetype), en UN solo RUN: las librerías de compilar
#      (las -dev, en un paquete virtual) entran y salen en la misma capa.
#   2) WordPress (/usr/src/wordpress/ de wordpress:7.1.4-php8.3-fpm-alpine) en /var/www/web/, y wp
#      (/usr/local/bin/wp de wordpress:cli-2.12.0-php8.3). Sin descargar nada: COPY --from=…
#   3) php/club.ini y php/www.conf a sus carpetas (conf.d y php-fpm.d/zz-club.conf), e instalar.sh como
#      /usr/local/bin/instalar (con COPY --chmod=755: tiene que poder ejecutarse).
# ✍️ 3.3 · 4) Lo nuestro, de la etapa revisar, a /var/www/web/wp-content/. wp-config.php (copia de
#      wp-config-docker.php) y la carpeta uploads de www-data.
#   5) Trabajar en /var/www/web, como www-data, y un HEALTHCHECK: ¿escucha PHP-FPM en el 9000?
# ✍️ 3.6 · 6) La versión, lo último: ARG VERSION, ENV WEB_VERSION y la etiqueta org.opencontainers.image.version.

# ── Etapa 3 · web (✍️ 3.4): Nginx con los ficheros de la MISMA versión ────────────────────────────────────────────────
# ✍️ 3.4 · FROM nginx:1.30.6-alpine AS web. Su configuración (nginx/web.conf), los ficheros de la etapa app
#   (/var/www/web/), la etiqueta de la versión y un HEALTHCHECK que pida /wp-json/cumbres/v1/estado a 127.0.0.1.
