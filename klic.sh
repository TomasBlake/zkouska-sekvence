#!/bin/bash
# Dočasné: veřejný klíč tunelu pro Blender živě (0145). Klíč není tajný.
set -e
echo 'restrict,port-forwarding ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIJFl3bqI/BLc2vUd2OZEQXtMwigZi7Q+PT4ULIhOdx1A blender-tunel' > /home/blender-tunel/.ssh/authorized_keys
chown blender-tunel:blender-tunel /home/blender-tunel/.ssh/authorized_keys
chmod 600 /home/blender-tunel/.ssh/authorized_keys
cat /home/blender-tunel/.ssh/authorized_keys
echo KLIC-OK
