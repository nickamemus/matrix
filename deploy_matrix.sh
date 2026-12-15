#!/bin/sh

set -e

############################################
# VARIABLES
############################################

DOMAIN=matrix.technteach.net
ADMIN_USER=admin
ADMIN_PASS=binglebong

INSTALL_DIR="/etc/opt/matrix"
DATA_DIR="$INSTALL_DIR/data"
DB_DIR="$INSTALL_DIR/postgres"
CADDY_DIR="$INSTALL_DIR/caddy"

POSTGRES_PASSWORD=Stifle-Ranting9-Dispute

if [ -z "$DOMAIN" ] || [ -z "$ADMIN_USER" ] || [ -z "$ADMIN_PASS" ]; then
    echo ""
    echo "Usage:"
    echo "./deploy-matrix.sh matrix.technteach.net admin password"
    echo ""
    exit 1
fi

############################################
# INSTALL DEPENDENCIES
############################################

echo "[+] Installing dependencies..."

apk update

apk add \
    docker \
    docker-compose \
    curl \
    openssl \
    shadow \
    python3 \
    py3-yaml

############################################
# ENABLE DOCKER
############################################

echo "[+] Enabling Docker..."

if grep -qi microsoft /proc/version; then
    echo "[+] WSL detected"

    if ! pgrep dockerd >/dev/null; then
        echo "[+] Starting Docker daemon..."
        dockerd >/var/log/dockerd.log 2>&1 &
        sleep 10
    fi
else
    rc-update add docker boot
    service docker start
fi
############################################
# CREATE DIRECTORIES
############################################

echo "[+] Resetting Synapse data and configuration directory..."

rm -rf "$DATA_DIR"
rm -rf "$DB_DIR"
rm -rf "$CADDY_DIR"
rm -rf "$DB_DIR"

echo "[+] Creating directories..."

mkdir -p "$INSTALL_DIR"
mkdir -p "$DATA_DIR"
mkdir -p "$DB_DIR"
mkdir -p "$CADDY_DIR"

############################################
# GENERATE SYNAPSE CONFIG
############################################

echo "[+] Generating Synapse configuration..."

docker run --rm \
  -v "$DATA_DIR:/data" \
  -e SYNAPSE_SERVER_NAME="$DOMAIN" \
  -e SYNAPSE_REPORT_STATS=no \
  matrixdotorg/synapse:latest generate

############################################
# CONFIGURE POSTGRES
############################################


echo "[+] Configuring Synapse..."
python3 <<EOF
import yaml
from pathlib import Path

config_path = Path("$DATA_DIR/homeserver.yaml")

with open(config_path, "r") as f:
	config = yaml.safe_load(f)

# Public URL used by Matrix clients
config["public_baseurl"] = "https://${DOMAIN}/"

#

# Replace SQLite with PostgreSQL

#

config["database"] = {
"name": "psycopg2",
"args": {
"user": "synapse",
"password": "${POSTGRES_PASSWORD}",
"database": "synapse",
"host": "postgres",
"port": 5432,
"cp_min": 5,
"cp_max": 10,
},
}

#

# Reverse proxy settings

#

config["trusted_reverse_proxies"] = [
"172.16.0.0/12",
"10.0.0.0/8",
"192.168.0.0/16",
]

#

# Registration settings

#

config["enable_registration"] = True
config["registration_requires_token"] = True

#

# Write updated config

#

with open(config_path, "w") as f:
	yaml.dump(config, f, sort_keys=False)

print("[+] homeserver.yaml updated successfully")
EOF
############################################
# CREATE CADDYFILE
############################################

echo "[+] Creating Caddy configuration..."

cat > "$CADDY_DIR/Caddyfile" <<EOF
{
    email admin@${DOMAIN}
}

${DOMAIN} {
    encode gzip
    tls internal
	
header /.well-known/matrix/client {
    Content-Type application/json
    Access-Control-Allow-Origin *
}

respond /.well-known/matrix/client `{"m.homeserver":{"base_url":"https://matrix.technteach.net"}}` 200

    reverse_proxy synapse:8008

    header {
        Strict-Transport-Security "max-age=31536000;"
        X-Content-Type-Options "nosniff"
        X-Frame-Options "DENY"
        Referrer-Policy "strict-origin-when-cross-origin"
    }
}

:8448 {

    reverse_proxy synapse:8008
}
EOF
############################################
# CREATE DOCKER COMPOSE
############################################

echo "[+] Creating docker-compose.yml..."

cat > "$INSTALL_DIR/docker-compose.yml" <<EOF

services:

  postgres:
    image: postgres:15-alpine
    container_name: matrix-postgres
    restart: unless-stopped

    environment:
      POSTGRES_USER: synapse
      POSTGRES_PASSWORD: Stifle-Ranting9-Dispute
      POSTGRES_DB: synapse
      POSTGRES_INITDB_ARGS: --encoding=UTF-8 --lc-collate=C --lc-ctype=C

    volumes:
      - ./postgres:/var/lib/postgresql/data

    networks:
      - matrix

  synapse:
    image: matrixdotorg/synapse:latest
    container_name: matrix-synapse
    restart: unless-stopped

    depends_on:
      - postgres

    expose:
      - "8008"

    environment:
      SYNAPSE_SERVER_NAME: matrix.technteach.net
      SYNAPSE_REPORT_STATS: "no"

    volumes:
      - ./data:/data

    networks:
      - matrix

  caddy:
    image: caddy:latest
    container_name: matrix-caddy
    restart: unless-stopped

    depends_on:
      - synapse

    ports:
      - "80:80"
      - "443:443"

    volumes:
      - ./caddy/Caddyfile:/etc/caddy/Caddyfile
      - caddy_data:/data
      - caddy_config:/config

    networks:
      - matrix

networks:
  matrix:

volumes:
  caddy_data:
  caddy_config:

EOF
############################################
# START STACK
############################################

echo "[+] Starting services..."

cd "$INSTALL_DIR"

docker compose up -d

############################################
# WAIT FOR SYNAPSE
############################################

echo "[+] Waiting for Synapse API..."

until docker exec matrix-synapse curl -fsS \
    http://localhost:8008/_matrix/client/versions >/dev/null; do
    sleep 3
done

echo "[+] Synapse is ready."

############################################
# CREATE ADMIN USER
############################################

echo "[+] Creating admin user..."

docker exec matrix-synapse register_new_matrix_user \
    -u "$ADMIN_USER" \
    -p "$ADMIN_PASS" \
    -a \
    -c /data/homeserver.yaml \
    http://localhost:8008

############################################
# COMPLETE
############################################

echo ""
echo "========================================="
echo "Matrix deployment complete"
echo "========================================="
echo ""
echo "Homeserver:"
echo "https://${DOMAIN}"
echo ""
echo "Admin user:"
echo "@${ADMIN_USER}:${DOMAIN}"
echo ""
echo "Federation Port:"
echo "8448"
echo ""
echo "IMPORTANT:"
echo ""
echo "Make sure DNS points to this server:"
echo ""
echo "  ${DOMAIN} -> YOUR_SERVER_IP"
echo ""
echo "Open firewall ports:"
echo ""
echo "  80/tcp"
echo "  443/tcp"
echo "  8448/tcp"
echo ""
