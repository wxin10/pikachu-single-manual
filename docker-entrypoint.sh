#!/bin/sh
set -eu

WWW_ROOT="/var/www/html"
MYSQL_DATA_DIR="/var/lib/mysql"
MYSQL_RUN_DIR="/run/mysqld"
MYSQL_SOCKET="${MYSQL_RUN_DIR}/mysqld.sock"
MYSQL_PID_FILE="${MYSQL_RUN_DIR}/mysqld.pid"
MYSQLD_BIN="$(command -v mariadbd || command -v mysqld)"
MYSQL_BIN="$(command -v mariadb || command -v mysql)"
MYSQLADMIN_BIN="$(command -v mariadb-admin || command -v mysqladmin)"
MYSQL_INSTALL_DB_BIN="$(command -v mariadb-install-db || command -v mysql_install_db)"
MYSQLD_PID=""
APACHE_PID=""

log() {
    printf '%s\n' "$1"
}

ensure_runtime_dirs() {
    install -d -o mysql -g mysql "${MYSQL_RUN_DIR}" "${MYSQL_DATA_DIR}"
    install -d -o root -g root /var/run/apache2
    chown -R mysql:mysql "${MYSQL_RUN_DIR}" "${MYSQL_DATA_DIR}"
}

initialize_mariadb() {
    if [ ! -d "${MYSQL_DATA_DIR}/mysql" ]; then
        "${MYSQL_INSTALL_DB_BIN}" \
            --user=mysql \
            --datadir="${MYSQL_DATA_DIR}" \
            --auth-root-authentication-method=normal \
            --skip-test-db >/dev/null
    fi
}

start_mariadb() {
    rm -f "${MYSQL_PID_FILE}"
    "${MYSQLD_BIN}" \
        --user=mysql \
        --datadir="${MYSQL_DATA_DIR}" \
        --socket="${MYSQL_SOCKET}" \
        --pid-file="${MYSQL_PID_FILE}" \
        --bind-address=127.0.0.1 \
        --port=3306 \
        --console &
    MYSQLD_PID="$!"
}

wait_for_mariadb() {
    attempts=0
    until "${MYSQLADMIN_BIN}" --protocol=socket --socket="${MYSQL_SOCKET}" -uroot ping --silent >/dev/null 2>&1; do
        attempts=$((attempts + 1))
        if [ "${attempts}" -ge 60 ]; then
            log "[!] MariaDB failed to become ready"
            exit 1
        fi
        sleep 1
    done
    log "[+] MariaDB started"
}

provision_database() {
    "${MYSQL_BIN}" --protocol=socket --socket="${MYSQL_SOCKET}" -uroot <<'SQL'
CREATE DATABASE IF NOT EXISTS `pikachu` CHARACTER SET utf8mb4 COLLATE utf8mb4_general_ci;
CREATE DATABASE IF NOT EXISTS `pkxss` CHARACTER SET utf8mb4 COLLATE utf8mb4_general_ci;
CREATE USER IF NOT EXISTS 'pikachu'@'127.0.0.1' IDENTIFIED BY 'pikachu';
CREATE USER IF NOT EXISTS 'pikachu'@'localhost' IDENTIFIED BY 'pikachu';
GRANT ALL PRIVILEGES ON *.* TO 'pikachu'@'127.0.0.1';
GRANT ALL PRIVILEGES ON *.* TO 'pikachu'@'localhost';
FLUSH PRIVILEGES;
SQL
    log "[+] Pikachu database and user created"
}

write_config() {
    target_file="$1"
    db_name="$2"
    cat > "${target_file}" <<EOF
<?php
session_start();
date_default_timezone_set('Asia/Shanghai');
header('Content-type:text/html;charset=utf-8');
define('DBHOST', '127.0.0.1');
define('DBUSER', 'pikachu');
define('DBPW', 'pikachu');
define('DBNAME', '${db_name}');
define('DBPORT', '3306');
?>
EOF
}

update_configs() {
    write_config "${WWW_ROOT}/inc/config.inc.php" "pikachu"
    write_config "${WWW_ROOT}/pkxss/inc/config.inc.php" "pkxss"
    chown -R www-data:www-data "${WWW_ROOT}"
    log "[+] Config files updated"
}

stop_mariadb() {
    if [ -S "${MYSQL_SOCKET}" ]; then
        "${MYSQLADMIN_BIN}" --protocol=socket --socket="${MYSQL_SOCKET}" -uroot shutdown >/dev/null 2>&1 || true
    elif [ -n "${MYSQLD_PID}" ] && kill -0 "${MYSQLD_PID}" >/dev/null 2>&1; then
        kill -TERM "${MYSQLD_PID}" >/dev/null 2>&1 || true
    fi
}

cleanup() {
    if [ -n "${APACHE_PID}" ] && kill -0 "${APACHE_PID}" >/dev/null 2>&1; then
        kill -TERM "${APACHE_PID}" >/dev/null 2>&1 || true
        wait "${APACHE_PID}" >/dev/null 2>&1 || true
    fi
    stop_mariadb
    exit 0
}

trap cleanup INT TERM

main() {
    ensure_runtime_dirs
    initialize_mariadb
    start_mariadb
    wait_for_mariadb
    provision_database
    update_configs

    rm -f /var/run/apache2/apache2.pid
    log "[+] Open /install.php in browser and initialize manually"

    apache2ctl -D FOREGROUND &
    APACHE_PID="$!"

    set +e
    wait "${APACHE_PID}"
    apache_status="$?"
    set -e

    stop_mariadb
    exit "${apache_status}"
}

main "$@"
