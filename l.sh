set -e
F=/root/n8n/Caddyfile.prodej
Z=$F.pred-authorization-$(date +%Y%m%d%H%M%S)
cp $F $Z
perl -0pi -e 's/header X-Blender-Klic "([0-9a-f]{64})"/header Authorization "Bearer $1"/; s/header_up -X-Blender-Klic/header_up -Authorization/' $F
grep -c 'header Authorization "Bearer [0-9a-f]\{64\}"' $F || { cp $Z $F; echo NEZMENENO; exit 1; }
docker run --rm -v $F:/etc/caddy/Caddyfile:ro dt-caddy-limit caddy validate --config /etc/caddy/Caddyfile --adapter caddyfile >/dev/null 2>&1 || { cp $Z $F; echo VRACENO; exit 1; }
cd /root/n8n && docker compose restart caddy >/dev/null 2>&1; sleep 3
docker ps --filter name=n8n-caddy --format '{{.Status}}'
echo AUTH-OK
