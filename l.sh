sed -n '/^blender.lonskylab.com/,/^}/p' /root/n8n/Caddyfile.prodej | python3 -c '
import sys, re, hashlib
t = sys.stdin.read()
t = re.sub(r"[0-9A-Za-z_\-]{24,}", lambda m: "<klic otisk " + hashlib.sha256(m.group(0).encode()).hexdigest()[:8] + " delka " + str(len(m.group(0))) + ">", t)
print(t)
' | grep -v "^\s*$" | head -45
ls -lt /root/n8n/ | grep Caddyfile | head -5
echo LOG-KONEC
