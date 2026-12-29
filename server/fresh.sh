#!/usr/bin/env bash
# Everything for a freshly reinstalled server: swap, Docker, gramsrv.
# The install keeps running if SSH drops; Ctrl+C only closes the log view.
set -euo pipefail
if ! swapon --show | grep -q .; then
  fallocate -l 4G /swapfile && chmod 600 /swapfile && mkswap /swapfile && swapon /swapfile
  echo '/swapfile none swap sw 0 0' >> /etc/fstab
fi
apt-get install -y docker.io docker-compose-v2 docker-buildx openssl python3 </dev/null
nohup bash /root/kg/server/install.sh > /root/install.log 2>&1 &
tail -f /root/install.log
