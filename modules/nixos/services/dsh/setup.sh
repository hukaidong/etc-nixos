# The root-owned directory is traversable, but only the designated service
# can read each private file. Keep the public certificate stable across boots.
set -eu
umask 077
cd "$STATE_DIRECTORY"

certificate() {
  local name=$1 dns=$2 owner=$3
  if ! test -s "$name.key" ||
      ! openssl verify -trusted "$name.crt" -verify_hostname "$dns" "$name.crt" >/dev/null 2>&1 ||
      ! openssl x509 -in "$name.crt" -noout -checkend 2592000 >/dev/null 2>&1; then
    openssl req -x509 -newkey ec -pkeyopt ec_paramgen_curve:prime256v1 \
      -noenc -days 365 -subj "/CN=$dns" -addext "subjectAltName=DNS:$dns" \
      -addext "basicConstraints=critical,CA:FALSE" -addext "extendedKeyUsage=serverAuth" \
      -keyout "$name.key.new" -out "$name.crt.new"
    chmod 0444 "$name.crt.new"
    mv "$name.key.new" "$name.key"
    mv "$name.crt.new" "$name.crt"
  fi
  chown "$owner" "$name.key"
  chmod 0400 "$name.key"
}

certificate nginx "$DSH_HOST" "$NGINX_USER"
# Verify the loopback listener before sending the proxy key, even when the
# user service is stopped and some other process could bind its port.
certificate backend localhost "$DSH_USER"

# Issue a fresh proxy credential each boot. A service restart in the same
# boot must leave the running peer's copy valid.
cd "$RUNTIME_DIRECTORY"
if ! test -s proxy.key || ! test -s proxy.conf; then
  key=$(openssl rand -hex 32)
  printf '%s\n' "$key" > proxy.key.new
  printf 'proxy_set_header X-DSH-Proxy-Key "%s";\n' "$key" > proxy.conf.new
  chmod 0400 proxy.key.new proxy.conf.new
  chown "$DSH_USER" proxy.key.new
  chown "$NGINX_USER" proxy.conf.new
  mv proxy.key.new proxy.key
  mv proxy.conf.new proxy.conf
fi
