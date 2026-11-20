#!/bin/bash
# Install the M832D CUPS filter into /usr/local (root-owned, persistent)
set -e
mkdir -p /usr/local/lib/m832d
cp -r /var/tmp/m832d/lib /var/tmp/m832d/filter /usr/local/lib/m832d/
chown -R root:root /usr/local/lib/m832d
chmod 755 /usr/local/lib/m832d/filter/rastertom832d
find /usr/local/lib/m832d -type d -exec chmod 755 {} \;
find /usr/local/lib/m832d -type f -exec chmod 644 {} \;
chmod 755 /usr/local/lib/m832d/filter/rastertom832d
ls -laR /usr/local/lib/m832d/filter/
echo "INSTALL OK"
