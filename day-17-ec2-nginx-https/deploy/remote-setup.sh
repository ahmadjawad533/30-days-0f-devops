#!/usr/bin/env bash
set -u
# Runs on the EC2 instance as root via sudo from run-web-lab.sh.
dnf install -y nginx python3 certbot >/dev/null
id -u lab17app >/dev/null 2>&1 || useradd --system --shell /usr/sbin/nologin --no-create-home lab17app
mkdir -p /opt/lab17-app /var/www/certbot
python3 -m venv /opt/lab17-app/venv
/opt/lab17-app/venv/bin/pip install --upgrade pip >/dev/null
/opt/lab17-app/venv/bin/pip install flask gunicorn >/dev/null
chown -R root:lab17app /opt/lab17-app
chmod -R 750 /opt/lab17-app

cp /tmp/lab17-stage/app.py /opt/lab17-app/app.py
cp /tmp/lab17-stage/lab17-app.service /etc/systemd/system/lab17-app.service
cp /tmp/lab17-stage/nginx-http-bootstrap.conf /etc/nginx/conf.d/lab17.conf

systemctl daemon-reload
systemctl enable --now lab17-app.service
nginx -t
systemctl enable --now nginx
