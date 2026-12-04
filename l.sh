set -e
F=/root/n8n/Caddyfile.prodej
Z=$F.pred-uklid-$(date +%Y%m%d%H%M%S)
cp $F $Z
perl -0pi -e 's/\tlog \{\n\t\tformat filter \{\n\t\t\tfields \{\n\t\t\t\trequest>headers delete\n\t\t\t\tresp_headers delete\n\t\t\t\}\n\t\t\}\n\t\}\n\t\@anth remote_ip [^\n]*\n/\tlog {\n\t\toutput discard\n\t}\n/; s/\t\@spatny \{.*?\thandle \@anth \{\n\t\trespond 412\n\t\}\n//s' $F
if grep -q "respond 412" $F || ! grep -q "output discard" $F; then cp $Z $F; echo NEZMENENO; exit 1; fi
docker run --rm -v $F:/etc/caddy/Caddyfile:ro dt-caddy-limit caddy validate --config /etc/caddy/Caddyfile --adapter caddyfile >/dev/null 2>&1 || { cp $Z $F; echo VRACENO; exit 1; }
cd /root/n8n && docker compose restart caddy >/dev/null 2>&1; sleep 3
docker ps --filter name=n8n-caddy --format '{{.Status}}'
sed -n '/^blender.lonskylab.com/,/^}/p' $F | sed 's/[0-9a-f]\{64\}/KLIC/'
echo UKLID-OK
