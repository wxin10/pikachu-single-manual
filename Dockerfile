FROM debian:12-slim

ENV DEBIAN_FRONTEND=noninteractive

RUN set -eux; \
    apt-get update; \
    apt-get install -y --no-install-recommends \
        apache2 \
        bash \
        mariadb-server \
        mariadb-client \
        php \
        php-cli \
        libapache2-mod-php \
        php-mysql \
        php-gd \
        php-curl \
        php-xml \
        php-mbstring \
        php-zip \
        ca-certificates; \
    a2enmod rewrite headers; \
    sed -ri '/<Directory \/var\/www\/>/,/<\/Directory>/ s/AllowOverride None/AllowOverride All/' /etc/apache2/apache2.conf; \
    printf 'ServerName 127.0.0.1\n' > /etc/apache2/conf-available/servername.conf; \
    a2enconf servername; \
    PHP_VERSION="$(php -r 'echo PHP_MAJOR_VERSION.".".PHP_MINOR_VERSION;')"; \
    PHP_APACHE_INI="/etc/php/${PHP_VERSION}/apache2/php.ini"; \
    sed -ri 's/^display_errors = .*/display_errors = On/' "${PHP_APACHE_INI}"; \
    sed -ri 's/^display_startup_errors = .*/display_startup_errors = On/' "${PHP_APACHE_INI}"; \
    sed -ri 's@^;?allow_url_fopen = .*@allow_url_fopen = On@' "${PHP_APACHE_INI}"; \
    sed -ri 's@^;?allow_url_include = .*@allow_url_include = On@' "${PHP_APACHE_INI}"; \
    mkdir -p /run/mysqld /var/run/apache2 /var/www/html /var/lib/mysql; \
    rm -rf /var/lib/apt/lists/*

COPY pikachu/ /var/www/html/
COPY docker-entrypoint.sh /usr/local/bin/docker-entrypoint.sh

RUN set -eux; \
    chmod +x /usr/local/bin/docker-entrypoint.sh; \
    chown -R www-data:www-data /var/www/html; \
    chown -R mysql:mysql /run/mysqld /var/lib/mysql

WORKDIR /var/www/html

EXPOSE 80

ENTRYPOINT ["/usr/local/bin/docker-entrypoint.sh"]
