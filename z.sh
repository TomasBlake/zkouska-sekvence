set -e
F=/root/n8n/Caddyfile.prodej
Z=$F.pred-diag-$(date +%Y%m%d%H%M%S)
cp $F $Z
perl -0pi -e 's/(blender\.lonskylab\.com \{\n)\tlog \{\n\t\toutput discard\n\t\}\n/$1\tlog {\n\t\tformat filter {\n\t\t\tfields {\n\t\t\t\trequest>headers delete\n\t\t\t\tresp_headers delete\n\t\t\t}\n\t\t}\n\t}\n\t\@anth remote_ip 160.79.104.0\/21 153.61.208.0\/20\n/' $F
perl -0pi -e 's/(\t\}\n)\thandle \{\n\t\trespond 404\n\t\}\n\}/$1\t\@spatny {\n\t\tremote_ip 160.79.104.0\/21 153.61.208.0\/20\n\t\theader Authorization "Bearer *"\n\t}\n\thandle \@spatny {\n\t\trespond 403\n\t}\n\t\@bezbearer {\n\t\tremote_ip 160.79.104.0\/21 153.61.208.0\/20\n\t\theader Authorization *\n\t}\n\thandle \@bezbearer {\n\t\trespond 401\n\t}\n\t\@apikey {\n\t\tremote_ip 160.79.104.0\/21 153.61.208.0\/20\n\t\theader X-Api-Key *\n\t}\n\thandle \@apikey {\n\t\trespond 409\n\t}\n\thandle \@anth {\n\t\trespond 412\n\t}\n\thandle {\n\t\trespond 404\n\t}\n}/' $F
grep -c "respond 412" $F || { cp $Z $F; echo NEZMENENO; exit 1; }
if ! docker run --rm -v $F:/etc/caddy/Caddyfile:ro dt-caddy-limit caddy validate --config /etc/caddy/Caddyfile --adapter caddyfile 2>&1 | tail -2; then cp $Z $F; echo VRACENO; exit 1; fi
docker run --rm -v $F:/etc/caddy/Caddyfile:ro dt-caddy-limit caddy validate --config /etc/caddy/Caddyfile --adapter caddyfile >/dev/null 2>&1 || { cp $Z $F; echo VRACENO; exit 1; }
cd /root/n8n && docker compose restart caddy >/dev/null 2>&1; sleep 3
docker ps --filter name=n8n-caddy --format '{{.Status}}'
echo DIAG-OK
