#!/bin/bash
set -e
C=/etc/ssh/sshd_config.d/50-blender-tunel.conf
sed -i 's/^\(\s*\)AllowTcpForwarding no/\1AllowTcpForwarding remote\n\1PermitListen none/' $C
cat $C
sshd -t && systemctl reload ssh
echo OPRAVA-OK
