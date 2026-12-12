#!/bin/bash
# Blender živě (0145) a sklad ↔ počítač režiséra (krok B, 4.523.0; rozhodnutí 0161 – návrh) – příprava serveru.
# Spouští se jako root: bash server-pripravit.sh   (konzole Hetzneru komolí znaky se Shiftem – postup stažení
# a kontroly otisku je v docs/nasazeni-gpu.md, oddíl 14). Idempotentní: opakované spuštění nic nerozbije, co už je
# hotové, přeskočí. Nic tajného neobsahuje a nic tajného nevypisuje (klíče, tokeny, obsah authorized_keys).
# Pořadí (B11): tenhle skript na serveru PŘED novým spustit.ps1 na počítači. Návrat: zálohy *.pred-sklad-<čas>,
# postup v docs/nasazeni-gpu.md, oddíl 14.
set -euo pipefail
N8N=/root/n8n
CADDYFILE=$N8N/Caddyfile.prodej
OVERRIDE=$N8N/docker-compose.override.yml
SSHD=/etc/ssh/sshd_config.d/50-blender-tunel.conf
KEYS=/home/blender-tunel/.ssh/authorized_keys
DOMENA=n8n.lonskylab.com
PORT=9292
STAMP=$(date +%Y%m%d-%H%M%S)
ZMENA_CADDY=0
fail() { echo "CHYBA: $*" >&2; exit 1; }
say() { printf '\n== %s\n' "$1"; }

say "0. Kontroly (jen čtení)"
[ "$(id -u)" = 0 ] || fail "spusť jako root"
command -v python3 >/dev/null || fail "chybí python3"
[ -f "$CADDYFILE" ] || fail "chybí $CADDYFILE"
[ -f "$OVERRIDE" ] || fail "chybí $OVERRIDE"
# Zveřejnění portu jen na 127.0.0.1 drží až Docker 28.0.0 a ne verze 28.2.0–28.3.2 s firewalld (CVE-2025-54388, B14).
DV=$(docker version --format '{{.Server.Version}}' 2>/dev/null || true)
[ -n "$DV" ] || fail "verze Dockeru nejde zjistit"
FW=ne
if systemctl is-active --quiet firewalld 2>/dev/null; then FW=ano; fi
python3 - "$DV" "$FW" <<'PY' || fail "Docker $DV (firewalld: $FW) nedrží port jen na 127.0.0.1 – nejdřív aktualizovat Docker (≥ 28.0.0, s firewalld ≥ 28.3.3)"
import re, sys
v = tuple(int(x) for x in re.findall(r'\d+', sys.argv[1])[:3])
bad = v < (28, 0, 0) or (sys.argv[2] == 'ano' and (28, 2, 0) <= v <= (28, 3, 2))
sys.exit(1 if bad else 0)
PY
echo "Docker $DV, firewalld: $FW – v pořádku"

say "1. Tunelový uživatel bez shellu"
id blender-tunel >/dev/null 2>&1 || adduser --disabled-password --gecos "" --shell /usr/sbin/nologin blender-tunel
if [ "$(getent passwd blender-tunel | cut -d: -f7)" != /usr/sbin/nologin ]; then usermod -s /usr/sbin/nologin blender-tunel; fi
install -d -o blender-tunel -g blender-tunel -m 0700 /home/blender-tunel/.ssh
touch "$KEYS"; chown blender-tunel:blender-tunel "$KEYS"; chmod 600 "$KEYS"
echo "přihlašovací shell: $(getent passwd blender-tunel | cut -d: -f7)"

say "2. Složka pro soket Blenderu (jen root a tunelový uživatel)"
echo "d /run/blender 0750 blender-tunel root -" > /etc/tmpfiles.d/blender.conf
systemd-tmpfiles --create /etc/tmpfiles.d/blender.conf

say "3. SSH: -R jen do soketu, -L jen na 127.0.0.1:$PORT, nic jiného"
NEW_SSHD=$(cat <<EOF
# Blender živě (0145) a sklad (krok B, 0161): -R do soketu Blenderu, -L jen na Caddy :$PORT hostitele. Nic jiného.
Match User blender-tunel
    AllowTcpForwarding local
    PermitOpen 127.0.0.1:$PORT
    PermitListen none
    AllowStreamLocalForwarding remote
    StreamLocalBindUnlink yes
    StreamLocalBindMask 0117
    X11Forwarding no
    AllowAgentForwarding no
    PermitTTY no
    ForceCommand /bin/false
    ClientAliveInterval 10
    ClientAliveCountMax 3
EOF
)
if [ -f "$SSHD" ] && [ "$(cat "$SSHD")" = "$NEW_SSHD" ]; then echo "beze změny"; else
  [ -f "$SSHD" ] && cp -p "$SSHD" "$SSHD.pred-sklad-$STAMP"
  printf '%s\n' "$NEW_SSHD" > "$SSHD"
  if sshd -t; then systemctl reload ssh 2>/dev/null || systemctl reload sshd; echo "nastaveno"
  else
    if [ -f "$SSHD.pred-sklad-$STAMP" ]; then cp -p "$SSHD.pred-sklad-$STAMP" "$SSHD"; else rm -f "$SSHD"; fi
    fail "sshd -t neprošlo – vráceno"
  fi
fi

say "4. Klíč tunelu: volby restrict, port-forwarding, permitopen, command (klíč se nevypisuje)"
OPTS='restrict,port-forwarding,permitopen="127.0.0.1:'$PORT'",command="/bin/false"'
cp -p "$KEYS" "$KEYS.pred-sklad-$STAMP"
python3 - "$KEYS" "$OPTS" <<'PY'
import re, sys
path, opts = sys.argv[1], sys.argv[2]
lines, out, n = open(path).read().splitlines(), [], 0
for l in lines:
    m = re.search(r'(^|\s)((ssh-ed25519|ssh-rsa|ecdsa-sha2-nistp\d+|sk-ssh-ed25519@openssh\.com) \S+.*)$', l)
    if m and not l.lstrip().startswith('#'):
        out.append(opts + ' ' + m.group(2)); n += 1
    else:
        out.append(l)
open(path, 'w').write('\n'.join(out) + ('\n' if out else ''))
print('klíčů upraveno:', n)
PY
chown blender-tunel:blender-tunel "$KEYS"; chmod 600 "$KEYS"
if cmp -s "$KEYS" "$KEYS.pred-sklad-$STAMP"; then rm -f "$KEYS.pred-sklad-$STAMP"; fi

say "5. Tajný klíč brány Blenderu (jen do souboru, nevypisuje se)"
if [ ! -s /root/blender-klic.txt ]; then (umask 077; openssl rand -hex 32 > /root/blender-klic.txt); fi

say "6. Caddy: blok Blenderu, druhá pojistka na veřejné doméně, posluchač :$PORT pro tunel"
cp -p "$CADDYFILE" "$CADDYFILE.pred-sklad-$STAMP"
cp -p "$OVERRIDE" "$OVERRIDE.pred-sklad-$STAMP"
vrat() { cp -p "$CADDYFILE.pred-sklad-$STAMP" "$CADDYFILE"; cp -p "$OVERRIDE.pred-sklad-$STAMP" "$OVERRIDE"; fail "$1 – zálohy vráceny"; }
if ! grep -q "blender.lonskylab.com" "$CADDYFILE"; then
  KLIC=$(cat /root/blender-klic.txt)
  cat >> "$CADDYFILE" <<EOF

# Blender živě (0145): jen adresy Anthropicu + klíč v hlavičce Authorization; jinak 404; bez záznamů.
blender.lonskylab.com {
	log {
		output discard
	}
	@povoleno {
		remote_ip 160.79.104.0/21 153.61.208.0/20
		header Authorization "Bearer $KLIC"
	}
	handle @povoleno {
		reverse_proxy unix//run/blender/mcp.sock {
			header_up Host 127.0.0.1:9191
			header_up -Origin
			header_up -Authorization
			flush_interval -1
		}
	}
	handle {
		respond 404
	}
}
EOF
  unset KLIC; ZMENA_CADDY=1
fi
python3 - "$CADDYFILE" "$DOMENA" "$PORT" <<'PY' || vrat "úprava Caddyfile se nepovedla"
import re, sys
path, domain, port = sys.argv[1], sys.argv[2], sys.argv[3]
text = open(path).read()
changed = False
if '/pokoje/sklad/*' not in text:
    lines, out, done = text.split('\n'), [], False
    for l in lines:
        out.append(l)
        if not done and not l.lstrip().startswith('#') and domain in l and l.rstrip().endswith('{'):
            out += ['\t# Sklad (krok B, 0161): vkládání z počítače jen přes tunel – veřejně 404 (druhá pojistka).',
                    '\thandle /pokoje/sklad/* {', '\t\trespond 404', '\t}']
            done = True
    if not done:
        sys.exit('blok domény ' + domain + ' v Caddyfile není')
    text, changed = '\n'.join(out), True
if 'http://:' + port + ' {' not in text:
    text = text.rstrip('\n') + '''

# Sklad ↔ počítač režiséra (krok B, 0161): jen z tunelu SSH (port zveřejněný jen na 127.0.0.1 hostitele), bez TLS,
# bez záznamu, bez stropu těla (mez místa hlídá dílna). Jen čtení s podpisem a vkládání s lístkem do dílny :8081.
http://:''' + port + ''' {
	@cteni {
		method GET
		path /pokoje/gpu/f/*
	}
	@vloz {
		method GET PUT
		path_regexp ^/pokoje/sklad/vloz/[0-9a-f]+$
	}
	handle @cteni {
		reverse_proxy dt-dilna:8081
	}
	handle @vloz {
		reverse_proxy dt-dilna:8081
	}
	handle {
		respond 404
	}
}
'''
    changed = True
if changed:
    open(path, 'w').write(text)
print('Caddyfile:', 'upraven' if changed else 'beze změny')
sys.exit(0)
PY
if ! cmp -s "$CADDYFILE" "$CADDYFILE.pred-sklad-$STAMP"; then ZMENA_CADDY=1; fi

say "7. Svazek soketu a port :$PORT jen na 127.0.0.1 v $OVERRIDE"
python3 - "$OVERRIDE" "$PORT" <<'PY' || vrat "úprava compose se nepovedla"
import re, sys
path, port = sys.argv[1], sys.argv[2]
lines = open(path).read().split('\n')
want = '127.0.0.1:%s:%s' % (port, port)
if any(want in l for l in lines):
    print('compose: port už je'); sys.exit(0)
# služba Caddy v override: řádek se svazkem Caddyfile.prodej (stejný kotvící bod jako dřív), odsazení klíče volumes
anchor = next((i for i, l in enumerate(lines) if 'Caddyfile.prodej:/etc/caddy/Caddyfile' in l), None)
if anchor is None:
    sys.exit('v override není svazek Caddyfile.prodej – služba Caddy nenalezena')
if not any('/run/blender:/run/blender' in l for l in lines):
    item = re.match(r'^(\s*)-', lines[anchor]).group(1)
    lines.insert(anchor + 1, item + '- /run/blender:/run/blender')
ind = lambda l: len(l) - len(l.lstrip(' '))
vol = next(i for i in range(anchor, -1, -1) if re.match(r'^\s*volumes:\s*$', lines[i]))
key = ind(lines[vol])
svc = next(i for i in range(vol - 1, -1, -1) if lines[i].strip() and ind(lines[i]) < key)
end = next((i for i in range(svc + 1, len(lines)) if lines[i].strip() and ind(lines[i]) <= ind(lines[svc])), len(lines))
while end > svc + 1 and not lines[end - 1].strip():
    end -= 1
ports = next((i for i in range(svc + 1, end) if ind(lines[i]) == key and re.match(r'^\s*ports:\s*$', lines[i])), None)
item = ' ' * key + '  - "' + want + '"'
if ports is None:
    lines[end:end] = [' ' * key + 'ports:', item]
else:
    lines.insert(ports + 1, item)
open(path, 'w').write('\n'.join(lines))
print('compose: port přidán')
PY
if ! cmp -s "$OVERRIDE" "$OVERRIDE.pred-sklad-$STAMP"; then ZMENA_CADDY=1; fi
(cd "$N8N" && docker compose config -q) || vrat "docker compose config neprošel"
# výstup do proměnné (ne roura do grep -q – s pipefail by SIGPIPE shodil kontrolu a vrátil zálohy); nic se nevypisuje
CFG=$(cd "$N8N" && docker compose config) || vrat "docker compose config neprošel"
grep -q "host_ip: 127.0.0.1" <<<"$CFG" || vrat "port $PORT není jen na 127.0.0.1"
unset CFG

say "8. Kontrola konfigurace Caddy"
IMG=$(docker inspect -f '{{.Config.Image}}' n8n-caddy-1 2>/dev/null || echo dt-caddy-limit)
docker run --rm -v "$CADDYFILE":/etc/caddy/Caddyfile:ro "$IMG" caddy validate --config /etc/caddy/Caddyfile --adapter caddyfile >/dev/null 2>&1 || vrat "Caddyfile neprošel kontrolou"
echo "Caddyfile v pořádku"

if [ "$ZMENA_CADDY" = 1 ]; then
  say "9. Nasazení Caddy (B11): na pár vteřin padnou všechny domény – n8n, prodej, MCP stroje živé směny"
  echo "Pokračuj, jen když v Base nic neběží (směna stroje, zadání u služby, snímání)."
  printf 'Restartovat Caddy teď? Napiš ano a Enter: '
  read -r ODPOVED </dev/tty || ODPOVED=
  if [ "$ODPOVED" = ano ]; then
    (cd "$N8N" && docker compose up -d caddy)
    sleep 3
    docker ps --filter name=n8n-caddy --format 'table {{.Names}}\t{{.Status}}'
  else
    echo "Caddy jsem nerestartoval. Až bude klid: cd /root/n8n && docker compose up -d caddy"
  fi
else
  say "9. Caddy beze změny – restart není potřeba"
fi

say "10. Sondy zdarma (jen čtení)"
ss -ltnp 2>/dev/null | grep ":$PORT " || echo "port $PORT na hostiteli zatím neposlouchá (Caddy nerestartován?)"
if curl -s -o /dev/null -w '%{http_code}' --max-time 5 "http://127.0.0.1:$PORT/" | grep -q 404; then echo "B-S2: 127.0.0.1:$PORT odpovídá 404 (Caddy) – v pořádku"; fi
sshd -T -C user=blender-tunel,host=x,addr=127.0.0.1 2>/dev/null | grep -Ei '^(allowtcpforwarding|permitopen|permitlisten|allowstreamlocalforwarding|forcecommand|permittty) ' || true
echo
echo "HOTOVO. Další krok podle docs/nasazeni-gpu.md (oddíl 14): dílna, pak nový spustit.ps1 na počítači."
