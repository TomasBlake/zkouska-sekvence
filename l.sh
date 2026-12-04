docker logs n8n-caddy-1 --since 15m 2>&1 | grep '"host":"blender.lonskylab.com"' | python3 -c '
import sys, json
for r in sys.stdin:
    try: d = json.loads(r)
    except Exception: continue
    q = d.get("request", {})
    print(q.get("remote_ip"), q.get("method"), q.get("uri", "")[:40], d.get("status"))
' | tail -15
echo LOG-KONEC
