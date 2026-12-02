set -e
F=/root/n8n/Caddyfile.prodej
cp $F $F.pred-hlavicka
sed -i 's/header Authorization "Bearer /header X-Blender-Klic "/; s/header_up -Authorization/header_up -X-Blender-Klic/' $F
grep -c 'X-Blender-Klic' $F
cd /root/n8n && docker compose restart caddy
sleep 3; docker compose ps caddy --format '{{.Status}}'
echo HLAVICKA-OK
