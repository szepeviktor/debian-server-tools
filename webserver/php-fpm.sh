#!/bin/bash
#
# DOCS          :https://salsa.debian.org/php-team/php/-/blob/debian/main/7.4/debian/changelog

Php_pager()
{
    if [ "$DISABLE_PHP_PAGER" == True ]; then
        cat
    else
        pager
    fi
}

# shellcheck disable=SC1091
source debian-setup-functions.inc.sh

set -e -x

test -n "$PHP"

PHP_FPM_DIR="/etc/php/${PHP}/fpm"
PHP_FPM_INI="${PHP_FPM_DIR}/php.ini"
PHP_TZ="UTC"
CWD="$(dirname "${BASH_SOURCE[0]}")"

# Later versions of Ondřej Surý's PHP-FPM "Depends: systemd | systemd-tmpfiles"
Pkg_install_quiet systemd-standalone-tmpfiles
# Alternative
# @nonDebian
#Pkg_install_quiet opentmpfiles

# @nonDebian
Pkg_install_quiet "php${PHP}-fpm" libpcre3 \
    "php${PHP}-curl" "php${PHP}-gd" "php${PHP}-intl" "php${PHP}-mysql" \
    "php${PHP}-sqlite3"
# Not compiled in every PHP binary: mbstring, xml
if [ -n "$(apt-cache madison "php${PHP}-mbstring" 2>/dev/null)" ]; then
    Pkg_install_quiet "php${PHP}-mbstring"
fi
if [ -n "$(apt-cache madison "php${PHP}-xml" 2>/dev/null)" ]; then
    Pkg_install_quiet "php${PHP}-xml"
fi

# FPM configuration
augtool --noautoload --transform "PHP incl ${PHP_FPM_DIR}/php-fpm.conf" <<EOF
set /files${PHP_FPM_DIR}/php-fpm.conf/global/process_control_timeout 30s
save
EOF

# php.ini for FPM
augtool --noautoload --transform "PHP incl ${PHP_FPM_INI}" <<EOF
set /files${PHP_FPM_INI}/PHP/user_ini.filename
set /files${PHP_FPM_INI}/PHP/expose_php Off
set /files${PHP_FPM_INI}/PHP/max_execution_time 65
set /files${PHP_FPM_INI}/PHP/memory_limit 128M
set /files${PHP_FPM_INI}/PHP/post_max_size 4M
# Full HD JPEG
#     rawtoppm 1920 1080 < /dev/urandom > random-fullhd.ppm
#     convert random-fullhd.ppm -quality 94 random-fullhd.jpg
set /files${PHP_FPM_INI}/PHP/upload_max_filesize 4M
set /files${PHP_FPM_INI}/PHP/allow_url_fopen Off
set /files${PHP_FPM_INI}/Date/date.timezone ${PHP_TZ}
set "/files${PHP_FPM_INI}/mail function/mail.add_x_header" Off
# Only Prg site is allowed
set /files${PHP_FPM_INI}/opcache/opcache.memory_consumption 256
set /files${PHP_FPM_INI}/opcache/opcache.interned_strings_buffer 16
# TODO Set opcache.restrict_api

# OPcache - There may be more than 2k files
#     find /home/ -type f -name "*.php" | wc -l
set /files${PHP_FPM_INI}/opcache/opcache.max_accelerated_files 10000

# APCu
set /files${PHP_FPM_INI}/apc/apc.enabled 1
set /files${PHP_FPM_INI}/apc/apc.shm_size 64M
save
EOF

# TODO Measure: realpath_cache_size = 16k
#               realpath_cache_ttl = 120
# https://www.scalingphpbook.com/best-zend-opcache-settings-tuning-config/

# Display PHP directives
DISABLE_PHP_PAGER="$(Data get-value auto-check-system "False")"
grep -E -v '^\s*(#|;|$)' "$PHP_FPM_INI" | Php_pager
# Disable "www" pool
mv "${PHP_FPM_DIR}/pool.d/www.conf" "${PHP_FPM_DIR}/pool.d/www.conf.default"
# Add skeletons
cp "${CWD}/phpfpm-pools/"* "${PHP_FPM_DIR}/"

# FIXME PHP timeouts
# - PHP max_execution_time
# - PHP max_input_time
# - FastCGI -idle-timeout
# - PHP-FPM pool request_terminate_timeout

# Suhosin extension
# Note: To disable
#     [suhosin]
#     suhosin.simulation = On
if Data get-values package.apt.sources "" | grep -q -F -x 'suhosin'; then
    # TODO Suhosin extension for PHP 7.x
    echo "Not yet released https://github.com/sektioneins/suhosin7/releases"
fi

# Use realpath cache despite open_basedir restriction
# https://github.com/Whissi/realpath_turbo
#Pkg_install_quiet php-realpath-turbo

# PHP security directives
#     suhosin.executor.disable_emodifier = On
#     suhosin.disable.display_errors = 1
#     suhosin.session.cryptkey = $(apg -m 32)

# PHP directives for Drupal
#     suhosin.get.max_array_index_length = 128
#     suhosin.post.max_array_index_length = 128
#     suhosin.request.max_array_index_length = 128

# PHP file modification time protection
# https://ioncube24.com/signup

# ionCube Loader
#     https://www.ioncube.com/loaders.php
#     zend_extension = ioncube_loader_lin_7.4.so
#     ic24.enable = Off

# Siteprotection
Dinstall monitoring/siteprotection.sh

# Compare enabled extensions
if [ "$(update-alternatives --list php | wc --lines)" -gt 1 ]; then
    for PHPV in $(update-alternatives --list php); do
        echo "$PHPV ..."; colordiff --unified <(php7.4 --modules) <($PHPV --modules)
    done
fi
