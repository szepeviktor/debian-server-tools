#!/bin/bash

set -e -x

# shellcheck disable=SC1091
source debian-setup-functions.inc.sh

# Consider libapache2-mod-qos (testing backport)
# Apache security
# - https://github.com/rfxn/linux-malware-detect
# - https://github.com/Neohapsis/NeoPI

CWD="$(dirname "${BASH_SOURCE[0]}")"

#apt-get install -y openssl apache2 apache2-utils
# Install-Recommends=false prevents installing: ssl-cert
Pkg_install_quiet --no-install-recommends apache2
# Path to certificates
mkdir /etc/ssl/localcerts

#     rotate 90
# Already "daily"
augtool --noautoload --transform 'Logrotate incl /etc/logrotate.d/apache2' <<'EOF'
setm /files/etc/logrotate.d/apache2/rule rotate 90
save
EOF

# Run as "_web" user
adduser --disabled-password --no-create-home --gecos "" --force-badname _web
augtool --noautoload --transform 'Shellvars incl /etc/apache2/envvars' <<'EOF'
set /files/etc/apache2/envvars/APACHE_RUN_USER _web
set /files/etc/apache2/envvars/APACHE_RUN_GROUP _web
save
EOF

# Log 404-s also
augtool --noautoload --transform 'Httpd incl /etc/apache2/apache2.conf' <<'EOF'
set /files/etc/apache2/apache2.conf/directive[.='LogLevel'] LogLevel
set /files/etc/apache2/apache2.conf/directive[.='LogLevel']/arg info
save
EOF

# Remove Location section
augtool --noautoload --transform 'Httpd incl /etc/apache2/mods-available/status.conf' <<'EOF'
rm /files/etc/apache2/mods-available/status.conf//Location[arg='/server-status']
save
EOF
# Modules
a2enmod actions rewrite headers deflate expires proxy_fcgi http2
cp -f "${CWD}/apache-conf-available/ssl-tlsref-modern.default" /etc/apache2/mods-available/ssl.conf
# ssl module depends on socache_shmcb
a2enmod ssl

# Configuration
# @TODO Add '<IfModule !module.c> Error "We need that module"' to confs and sites.
cp -f "${CWD}/apache-conf-available/"*.conf /etc/apache2/conf-available/
cp -a "${CWD}/apache-conf-available/h5bp" /etc/apache2/conf-available/
cp -f "${CWD}/apache-sites-available/"*.conf /etc/apache2/sites-available/
# Security through obscurity
augtool --noautoload --transform 'Httpd incl /etc/apache2/conf-available/security.conf' <<'EOF'
set /files/etc/apache2/conf-available/security.conf/directive[.='ServerTokens'] ServerTokens
set /files/etc/apache2/conf-available/security.conf/directive[.='ServerTokens']/arg Prod
save
EOF
# php-fpm.conf is not enabled, use settings per vhost
a2enconf logformats admin-address h5bp http2

# Unnecessary
a2dismod -f negotiation
a2disconf localized-error-pages

# robots.txt
printf 'User-agent: *\nDisallow: /\n# Please stop sending further requests.\n' >/var/www/html/robots.txt

# Log search
Dinstall monitoring/logsearch.sh

# Run as APACHE_RUN_* user and group
service apache2 restart
