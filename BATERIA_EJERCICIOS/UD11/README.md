# Batería UD11 · La web del Club Las Cumbres, en contenedores

Batería **opcional** de la UD11 de IAW: no se entrega y no cuenta para la nota. Las explicaciones y las pistas están en
la página de la batería, en la web de la asignatura («🏋️ Practicar»).

## Antes de empezar

Solo necesitas **Docker** (el de la práctica 1) y unos **600 MB de memoria libres** (el banco y tu web a la vez).

```bash
unzip kit-iaw-bateria-ud11.zip
cd iaw-bateria-ud11
./bateria.sh arrancar        # el banco de pruebas (bloques 1 y 2): http://localhost:8098
./bateria.sh comprobar       # al principio, solo los ejemplos 👀 en verde: 3 de 30
code .
```

| Orden | Para qué |
|---|---|
| `./bateria.sh arrancar` | El banco de pruebas, con **tu** tema y **tu** plugin montados: http://localhost:8098 (`admin` / `banco-de-pruebas`) |
| `./bateria.sh comprobar [N]` | Comprueba todo, o solo el bloque N con más pistas |
| `./bateria.sh wp …` | Una orden de `wp` en el banco: `./bateria.sh wp theme list` |
| `./bateria.sh construir` | (Bloque 3 en adelante) construye **tus** imágenes y arranca **tu** web: http://localhost:8099 |
| `./bateria.sh estado` · `logs` | Cómo están tus contenedores · lo último que ha dicho cada uno |
| `./bateria.sh parar` · `desde-cero` | Lo apaga todo (los datos se quedan) · borra los datos del banco y de tu web (tus ficheros se quedan) |

## Qué tocas tú

Todo está en `web-cumbres/`: es **tu proyecto**, lo que iría a Git.

| Bloque | Dónde |
|---|---|
| 1 · El tema hijo | `wp-content/themes/cumbres-hijo/` y `predicciones.txt` |
| 2 · El plugin del club | `wp-content/plugins/cumbres-salidas/cumbres-salidas.php` |
| 3 · El Dockerfile, etapa a etapa | `Dockerfile` |
| 4 · compose.yaml y los secretos | `compose.yaml`, `.env` (copia de `.env.ejemplo`), `.gitignore` y `.dockerignore` |
| 5 · Lo que sobrevive: los volúmenes | `compose.yaml` y `nginx/web.conf` |
| 6 · Memoria y una versión nueva | `compose.yaml` y `php/www.conf` |
| ✍️ | `respuestas.md` |
