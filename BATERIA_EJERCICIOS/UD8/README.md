# Batería UD8 · El Club de Montaña Las Cumbres, con WP-CLI

Batería **opcional** de la UD8 de IAW: no se entrega y no cuenta para la nota. Las explicaciones y las pistas están en la
página de la batería, en la web de la asignatura («🏋️ Practicar»).

## Antes de empezar

Solo necesitas **Docker** (el de la práctica 1). En tu ordenador no se instala nada más. Todo se hace con `./bateria.sh`:

```bash
unzip kit-iaw-bateria-ud8.zip
cd iaw-bateria-ud8
./bateria.sh arrancar        # la 1.ª vez deja la web como al final de la batería UD7 (necesita internet)
./bateria.sh comprobar       # al principio, solo los ejemplos 👀 en verde: 3 de 36
code .
```

| Orden | Para qué |
|---|---|
| `./bateria.sh arrancar` | Levanta la web: https://cumbres.localhost:8454 (`presidencia` / `Presidencia-Cumbres-2026`) |
| `./bateria.sh comprobar [N]` | Comprueba todo, o solo el bloque N con más pistas |
| `./bateria.sh montar` | Lanza tu `trabajo/montar.sh` |
| `./bateria.sh cumbres ORDEN` | Lanza tu `trabajo/cumbres.sh`: `./bateria.sh cumbres informe` |
| `./bateria.sh wp …` | Una orden de wp-cli, para probar o mirar: `./bateria.sh wp user list` |
| `./bateria.sh terminal` | Una terminal en el contenedor `admin`, la de un administrador (`exit` para salir) |
| `./bateria.sh mariadb` | La consola de MariaDB como root, para mirar |
| `./bateria.sh logs` | El log de errores de Nginx |
| `./bateria.sh parar` · `desde-cero` | Lo apaga todo · la web como al principio (tus scripts de `trabajo/` se quedan) |

## Qué tocas tú

| Bloque | Dónde |
|---|---|
| 1 · WP-CLI y salidas para scripts | `trabajo/cumbres.sh` y `predicciones.txt` |
| 2 · Usuarios y perfiles | `trabajo/montar.sh` |
| 3 · Módulos y plantillas | `trabajo/montar.sh` |
| 4 · Importar y exportar | `trabajo/montar.sh` y `trabajo/cumbres.sh` |
| 5 · Sindicación | `trabajo/montar.sh` |
| 6 · Copias y actualizaciones | `trabajo/cumbres.sh` |
| 7 · Integrador: la web se muda | `wp search-replace` y `trabajo/crontab` |
| ✍️ | `respuestas.md` |
