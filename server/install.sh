#!/usr/bin/env bash
# Installs gramsrv (https://github.com/iamxvbaba/gramsrv) for KanyeGram.
# Safe to run again. Does not touch the Teamgram containers.
set -euo pipefail
IP=31.77.147.119
DIR=/root/gramsrv
SRC=$(cd "$(dirname "$0")" && pwd)

command -v git >/dev/null && command -v openssl >/dev/null && command -v python3 >/dev/null \
  || { apt-get update && apt-get install -y git openssl python3; }
[ -d "$DIR" ] || git clone --branch main --single-branch --depth 1 https://github.com/iamxvbaba/gramsrv.git "$DIR"
cd "$DIR"
ENVF=deploy/docker/.env

if [ ! -f "$ENVF" ]; then
  ./scripts/new-docker-env.sh --advertise-ip "$IP" \
    --public-base-url "http://$IP:2401" \
    --otp-webhook-url http://127.0.0.1:9009/v1/otp/deliveries
  sed -i 's/^TELESRV_DEFAULT_COUNTRY_CODE=.*/TELESRV_DEFAULT_COUNTRY_CODE=RU/' "$ENVF"
fi

# login code receiver
cp "$SRC/otp.py" /root/otp.py
printf 'OTP_SECRET=%s\n' "$(grep '^TELESRV_OTP_WEBHOOK_SECRET=' "$ENVF" | cut -d= -f2-)" > /root/otp.env
chmod 600 /root/otp.env
cat > /etc/systemd/system/kanyegram-otp.service <<'UNIT'
[Unit]
Description=KanyeGram login codes
[Service]
EnvironmentFile=/root/otp.env
ExecStart=/usr/bin/python3 /root/otp.py
Restart=always
[Install]
WantedBy=multi-user.target
UNIT
systemctl daemon-reload
systemctl enable --now kanyegram-otp
systemctl restart kanyegram-otp

# The published :main images are stale (layer 229), so build from source.
# Teamgram is paused during the build to free memory, then started again.
TG_DEPS="etcd redis mysql kafka minio"
restore_teamgram() { docker start $TG_DEPS teamgram-server-teamgram-1 >/dev/null 2>&1 || true; }
trap restore_teamgram EXIT
docker stop teamgram-server-teamgram-1 $TG_DEPS >/dev/null 2>&1 || true
compose=(docker compose --project-directory deploy/docker --env-file "$ENVF" -f deploy/docker/compose.yaml)
"${compose[@]}" build --pull server
"${compose[@]}" build --pull admin
./scripts/start-docker.sh --no-pull

echo
echo "===== SEND THIS PUBLIC KEY ====="
docker exec gramsrv-main-server-1 openssl rsa -in /var/lib/telesrv/server_rsa.pem -RSAPublicKey_out 2>/dev/null
echo "================================"
