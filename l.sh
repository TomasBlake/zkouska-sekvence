K=$(tr -d ' \r\n' < /root/blender-klic.txt)
echo "OTISK SERVER: $(printf '%s' "$K" | sha256sum | cut -c1-8)  delka ${#K}"
echo "V BRANE SHODNY: $(grep -c "Bearer $K\"" /root/n8n/Caddyfile.prodej)"
echo LOG-KONEC
