#!/bin/sh
set -eu
export ELDORIA_PORT=8443
export ELDORIA_DATA="${ELDORIA_DATA:-/tmp/eldoria-data}"
sh /app/Server/server.sh &
pid=$!
trap 'kill "$pid" 2>/dev/null || true' EXIT
trap 'exit 0' TERM INT
cat >/tmp/eldoria-nginx.conf <<EOF
pid /tmp/eldoria-nginx.pid;
error_log stderr;
events {}
http {
  access_log off;
  server {
    listen ${PORT:-10000};
    location / {
      proxy_pass http://127.0.0.1:8443;
      proxy_http_version 1.1;
      proxy_set_header Upgrade \$http_upgrade;
      proxy_set_header Connection "upgrade";
      proxy_read_timeout 120s;
      proxy_send_timeout 120s;
    }
  }
}
EOF
nginx -c /tmp/eldoria-nginx.conf -g 'daemon off;' &
proxy=$!
trap 'kill "$pid" "$proxy" 2>/dev/null || true' EXIT
while kill -0 "$pid" 2>/dev/null && kill -0 "$proxy" 2>/dev/null; do sleep 2; done
exit 1
