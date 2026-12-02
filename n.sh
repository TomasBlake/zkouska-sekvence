set -e
N=$(tr -dc 0-9a-f < /root/novy-klic.txt)
[ ${#N} -eq 64 ] || { echo "SPATNA-DELKA ${#N}"; exit 1; }
O=$(tr -d ' \r\n' < /root/blender-klic.txt)
F=/root/n8n/Caddyfile.prodej
cp $F $F.pred-novy-klic
sed -i "s/$O/$N/" $F
grep -q "Bearer $N" $F || { cp $F.pred-novy-klic $F; echo NENAHRAZENO; exit 1; }
printf '%s\n' "$N" > /root/blender-klic.txt; chmod 600 /root/blender-klic.txt; rm -f /root/novy-klic.txt
cd /root/n8n && docker compose restart caddy
sleep 3; docker compose ps caddy
echo KLIC-VYMENEN
