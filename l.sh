docker logs n8n-caddy-1 --since 10m 2>&1 | grep http.log.access | grep blender | python3 -c '
import sys, json
for r in sys.stdin:
    try: d = json.loads(r)
    except Exception: continue
    q = d.get("request", {})
    print(q.get("remote_ip"), q.get("method"), q.get("uri", "")[:30], d.get("status"))
' | tail -12
echo LOG-KONEC
