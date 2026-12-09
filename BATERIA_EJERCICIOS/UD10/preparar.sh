#!/usr/bin/env bash
# preparar.sh — Deja la cuenta como la recibe el club: VACÍA salvo el administrador (usuario «administrador» con
# AdministratorAccess) y su perfil «admin» en trabajo/.aws/. Reinicia «aws»: todo lo demás se pierde.
# Lo lanza ./bateria.sh arrancar cuando hace falta (y ./bateria.sh desde-cero).
set -euo pipefail
cd "$(dirname "$0")"
docker compose up -d >/dev/null 2>&1
docker compose restart aws >/dev/null 2>&1
for _ in $(seq 30); do docker compose exec -T cli sh -c 'exec 3<>/dev/tcp/aws/5000' 2>/dev/null && break; sleep 1; done
a() { docker compose exec -T cli env -u AWS_PROFILE AWS_ACCESS_KEY_ID=arranque AWS_SECRET_ACCESS_KEY=arranque \
      AWS_DEFAULT_REGION=us-east-1 aws "$@"; }
a iam create-user --user-name administrador >/dev/null
a iam attach-user-policy --user-name administrador --policy-arn arn:aws:iam::aws:policy/AdministratorAccess
read -r id secreto < <(a iam create-access-key --user-name administrador \
    --query 'AccessKey.[AccessKeyId,SecretAccessKey]' --output text | tr -d '\r')
docker run --rm -v "$PWD/trabajo":/t alpine:3.20 sh -c 'rm -rf /t/.aws /t/club.pem /t/mfa-presidencia.png /t/inventario.csv'
mkdir -p trabajo/.aws
printf '[admin]\naws_access_key_id = %s\naws_secret_access_key = %s\n' "$id" "$secreto" > trabajo/.aws/credentials
printf '[profile admin]\nregion = us-east-1\noutput = table\n' > trabajo/.aws/config
chmod 600 trabajo/.aws/credentials
echo "Cuenta vacía: solo existe «administrador» (perfil admin)."
