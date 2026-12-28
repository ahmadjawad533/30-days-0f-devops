#!/usr/bin/env bash
set -u
# Runs on the EC2 instance. Modes: selfsigned | staging | production
MODE="${1:-}"
DOMAIN="${2:-}"
EMAIL="${3:-}"
ACCEPT_TOS="${4:-no}"

if [[ "${MODE}" == "selfsigned" ]]; then
  mkdir -p /etc/ssl/lab17
  openssl req -x509 -nodes -newkey rsa:2048 -days 1 \
    -keyout /etc/ssl/lab17/privkey.pem \
    -out /etc/ssl/lab17/fullchain.pem \
    -subj "/CN=localhost" >/dev/null 2>&1
  CERT="/etc/ssl/lab17/fullchain.pem"
  KEY="/etc/ssl/lab17/privkey.pem"
  SNAME="_"
elif [[ "${MODE}" == "staging" ]] || [[ "${MODE}" == "production" ]]; then
  [[ "${ACCEPT_TOS}" == "yes" ]] || { echo "Error: LAB17_ACCEPT_LE_TOS=yes required." >&2; exit 1; }
  EXTRA_FLAG=""
  [[ "${MODE}" == "staging" ]] && EXTRA_FLAG="--staging"
  certbot certonly --webroot -w /var/www/certbot -d "${DOMAIN}" -m "${EMAIL}" --agree-tos --non-interactive ${EXTRA_FLAG}
  CERT="/etc/letsencrypt/live/${DOMAIN}/fullchain.pem"
  KEY="/etc/letsencrypt/live/${DOMAIN}/privkey.pem"
  SNAME="${DOMAIN}"
else
  echo "Error: invalid TLS mode '${MODE}'" >&2
  exit 1
fi

sed -e "s|@SERVER_NAME@|${SNAME}|g" \
    -e "s|@SSL_CERT@|${CERT}|g" \
    -e "s|@SSL_KEY@|${KEY}|g" \
    /tmp/lab17-stage/nginx-tls.conf.template > /etc/nginx/conf.d/lab17.conf

nginx -t
systemctl reload nginx
