#!/bin/sh
# Arranque del contenedor «nube»: el reenvío de *.localhost:8455 a nginx y luego lo de siempre de la imagen.
# *.localhost es siempre 127.0.0.1: sin esto, cuando Nextcloud pida https://sso.localhost:8455/… para comprobar un
# inicio de sesión, se estaría llamando a sí mismo.
socat TCP-LISTEN:8455,fork,reuseaddr,bind=127.0.0.1 TCP:nginx:8455 &
exec /entrypoint.sh apache2-foreground
