echo "== radku s blender za 40 min:"
docker logs n8n-caddy-1 --since 40m 2>&1 | grep -c blender
echo "== posledni pristupy na blender:"
docker logs n8n-caddy-1 --since 40m 2>&1 | grep blender | python3 -c '
import sys, json
for r in sys.stdin:
    try: d = json.loads(r)
    except Exception:
        print("TEXT", r[:150].strip()); continue
    q = d.get("request", {})
    print(d.get("level"), d.get("logger"), q.get("remote_ip"), q.get("method"), q.get("uri", "")[:30], d.get("status"), str(d.get("msg"))[:60])
' | tail -12
echo "== DNS:"; getent hosts blender.lonskylab.com
echo LOG-KONEC
