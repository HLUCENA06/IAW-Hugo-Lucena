# Batería UD10 · La cuenta de AWS del Club Las Cumbres (en un AWS de mentira)

Batería **opcional** de la UD10 de IAW: no se entrega y no cuenta para la nota. Las explicaciones y las pistas están en
la página de la batería, en la web de la asignatura («🏋️ Practicar»).

## Antes de empezar

Solo necesitas **Docker** (el de la práctica 1). No hace falta cuenta de AWS ni internet (después de descargar las
imágenes): todo se habla con **moto**, un AWS de mentira que responde como el de verdad y **aplica los permisos** de IAM.

```bash
unzip kit-iaw-bateria-ud10.zip
cd iaw-bateria-ud10
./bateria.sh arrancar        # la 1.ª vez, un par de minutos (las imágenes de la UD10; si ya las tienes, no se descargan)
./bateria.sh comprobar       # al principio, solo los ejemplos 👀 en verde: 2 de 30
code .
```

| Orden | Para qué |
|---|---|
| `./bateria.sh arrancar` | Levanta el simulador; si la cuenta está vacía, la prepara y lanza tu `club.sh crear` |
| `./bateria.sh comprobar [N]` | Comprueba todo, o solo el bloque N con más pistas |
| `./bateria.sh club ORDEN` | Tu `trabajo/club.sh`: `club crear` · `club quien tesoreria` · `club inventario` · `club limpiar` |
| `./bateria.sh aws …` | Una orden de `aws` para probar o mirar: `aws iam list-users` · `aws --profile tesoreria s3 ls` |
| `./bateria.sh terminal` | Una terminal con la CLI (`exit` para salir) |
| `./bateria.sh desde-cero` | La cuenta vacía otra vez y `club.sh crear` (tus ficheros se quedan) |
| `./bateria.sh parar` | Lo apaga todo. ⚠️ moto lo guarda en memoria: la cuenta se pierde, y `arrancar` la rehace con tu script |

## Qué tocas tú

| Bloque | Dónde |
|---|---|
| 1 · ¿Quién soy? La CLI y los perfiles | `trabajo/club.sh` y `predicciones.txt` |
| 2 · IAM: grupos y personas | `trabajo/club.sh` |
| 3 · Una política propia: permisos justos | `trabajo/politicas/fotos.json` y `trabajo/club.sh` |
| 4 · S3: el sitio de las fotos | `trabajo/club.sh` |
| 5 · EC2: el servidor web del club | `trabajo/club.sh` |
| 6 · Integrador: la cuenta, en orden | `trabajo/club.sh` (`inventario` y `limpiar`) |
| ✍️ | `respuestas.md` |

## Lo que cambia en el Learner Lab (⚠️ comprobar en Learner Lab)

El script es el mismo; lo único distinto es **a quién se habla** (`AWS_ENDPOINT_URL` en `compose.yaml`). Al pasarlo
al Learner Lab, ten en cuenta:

- El Learner Lab **no deja** crear usuarios ni grupos de IAM (su rol, `LabRole`, lo tiene prohibido): los bloques 2 y 3
  se ensayan aquí, y allí se usan los permisos que trae el laboratorio.
- La cuenta no es `123456789012` ni hay perfil `admin`: allí las credenciales salen de «AWS Details» y caducan con la
  sesión (unas 4 horas).
- Las instancias de verdad **cuestan crédito**: `club.sh limpiar` y, al acabar, terminarlas.
- El bucket tiene que tener un **nombre único en todo el mundo**: `cumbres-fotos` seguramente ya existe; añádele algo tuyo.
