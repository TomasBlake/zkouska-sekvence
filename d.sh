#!/bin/bash
sshd -T -C user=blender-tunel,host=x,addr=1.1.1.1 | grep -iE 'forward|streamlocal|permitlisten|permitopen|forcecommand'
echo ---; grep -rniE 'forward|disable|Match|Include' /etc/ssh/sshd_config /etc/ssh/sshd_config.d/
echo ---; journalctl -u ssh --since -30min --no-pager -o cat | grep -iE 'forward|refus|denied|streamlocal|error' | tail -n 15
