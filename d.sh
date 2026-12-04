S=/run/blender/mcp.sock
echo "== SOKET"; ls -l /run/blender
echo "== SOKET V CADDY"; docker exec n8n-caddy-1 ls -l /run/blender 2>&1
B='{"jsonrpc":"2.0","id":1,"method":"initialize","params":{"protocolVersion":"2025-06-18","capabilities":{},"clientInfo":{"name":"test","version":"1"}}}'
for P in / /mcp /mcp/; do
  echo "== CESTA $P"
  curl -sS -m 10 --unix-socket $S -o /tmp/o.txt -w "kod %{http_code}\n" \
    -H 'Host: 127.0.0.1:9191' -H 'Content-Type: application/json' \
    -H 'Accept: application/json, text/event-stream' -d "$B" http://127.0.0.1:9191$P
  head -c 160 /tmp/o.txt; echo
done
rm -f /tmp/o.txt
echo "== CADDY CHYBY"; docker logs n8n-caddy-1 --since 20m 2>&1 | grep -i blender | grep -iv '"level":"info"' | tail -4 | cut -c1-260
echo "== KONEC"
