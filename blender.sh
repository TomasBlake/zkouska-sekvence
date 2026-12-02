#!/bin/bash
# Blender živě (0145) – příprava serveru. Spouští se jako root: bash server-pripravit.sh
# Nic tajného neobsahuje. Klíč se vygeneruje tady a uloží jen do /root/blender-klic.txt.
set -euo pipefail
N8N=/root/n8n
CADDYFILE=$N8N/Caddyfile.prodej
OVERRIDE=$N8N/docker-compose.override.yml
STAMP=$(date +%Y%m%d-%H%M%S)

echo "== 1. Tunelový uživatel bez shellu"
id blender-tunel >/dev/null 2>&1 || adduser --disabled-password --gecos "" --shell /usr/sbin/nologin blender-tunel
install -d -o blender-tunel -g blender-tunel -m 0700 /home/blender-tunel/.ssh
touch /home/blender-tunel/.ssh/authorized_keys
chown blender-tunel:blender-tunel /home/blender-tunel/.ssh/authorized_keys
chmod 600 /home/blender-tunel/.ssh/authorized_keys

echo "== 2. Složka pro soket (vidí ji jen root a tunelový uživatel; do Caddy se připojí jako svazek)"
echo "d /run/blender 0750 blender-tunel root -" > /etc/tmpfiles.d/blender.conf
systemd-tmpfiles --create /etc/tmpfiles.d/blender.conf

echo "== 3. SSH: tunelový uživatel smí jen přeposlat do soketu"
cat > /etc/ssh/sshd_config.d/50-blender-tunel.conf <<'EOF'
Match User blender-tunel
    AllowTcpForwarding no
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
sshd -t
systemctl reload ssh || systemctl reload sshd

echo "== 4. Tajný klíč (jen do souboru, nevypisuje se)"
if [ ! -s /root/blender-klic.txt ]; then
  umask 077; openssl rand -hex 32 > /root/blender-klic.txt
fi
KLIC=$(cat /root/blender-klic.txt)

echo "== 5. Caddy: nová adresa blender.lonskylab.com (záloha $CADDYFILE.pred-blender-$STAMP)"
cp "$CADDYFILE" "$CADDYFILE.pred-blender-$STAMP"
cp "$OVERRIDE" "$OVERRIDE.pred-blender-$STAMP"
if ! grep -q "blender.lonskylab.com" "$CADDYFILE"; then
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
fi

echo "== 6. Svazek se soketem do kontejneru Caddy"
if ! grep -q "/run/blender" "$OVERRIDE"; then
  sed -i 's#^\(\s*\)- ./Caddyfile.prodej:/etc/caddy/Caddyfile:ro#&\n\1- /run/blender:/run/blender#' "$OVERRIDE"
fi
grep -q "/run/blender" "$OVERRIDE" || { echo "CHYBA: svazek se nepřidal, vracím"; cp "$OVERRIDE.pred-blender-$STAMP" "$OVERRIDE"; exit 1; }

echo "== 7. Kontrola konfigurace Caddy před nasazením"
if ! docker run --rm -v "$CADDYFILE":/etc/caddy/Caddyfile:ro dt-caddy-limit caddy validate --config /etc/caddy/Caddyfile --adapter caddyfile; then
  echo "CHYBA: konfigurace neprošla, vracím zálohy"
  cp "$CADDYFILE.pred-blender-$STAMP" "$CADDYFILE"; cp "$OVERRIDE.pred-blender-$STAMP" "$OVERRIDE"; exit 1
fi

echo "== 8. Nasazení (Caddy se na pár vteřin restartuje)"
cd $N8N && docker compose up -d caddy
sleep 3
docker ps --filter name=n8n-caddy --format 'table {{.Names}}\t{{.Status}}'

echo
echo "HOTOVO. Klíč je v /root/blender-klic.txt (zobrazit: cat /root/blender-klic.txt)."
echo "Zbývá: veřejný klíč tunelu do /home/blender-tunel/.ssh/authorized_keys a záznam DNS blender.lonskylab.com."
