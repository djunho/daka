#!/bin/bash

set -euo pipefail

: "${MYSQL_EXPORTER_USER:?init: MYSQL_EXPORTER_USER not set}"
: "${MYSQL_EXPORTER_PASSWORD:?init: MYSQL_EXPORTER_PASSWORD not set}"
: "${MYSQL_ROOT_PASSWORD:?init: MYSQL_ROOT_PASSWORD not set}"

[[ "$MYSQL_EXPORTER_USER" =~ ^[a-zA-Z0-9_]+$ ]] ||
    { echo "init: invalid exporter username" >&2; exit 1; }

password_hex=$(printf '%s' "$MYSQL_EXPORTER_PASSWORD" |
    od -An -v -tx1 | tr -d ' \n')

MYSQL_PWD="$MYSQL_ROOT_PASSWORD" mariadb --protocol=socket --user=root <<SQL
SET @exporter_hash = QUOTE(PASSWORD(UNHEX('$password_hex')));
SET @exporter_auth = CONCAT(
    'CREATE USER IF NOT EXISTS ''${MYSQL_EXPORTER_USER}''@''%'' IDENTIFIED BY PASSWORD ',
    @exporter_hash
);
PREPARE exporter_auth FROM @exporter_auth;
EXECUTE exporter_auth;
DEALLOCATE PREPARE exporter_auth;

SET @exporter_alter = CONCAT(
    'ALTER USER ''${MYSQL_EXPORTER_USER}''@''%'' IDENTIFIED BY PASSWORD ',
    @exporter_hash
);
PREPARE exporter_alter FROM @exporter_alter;
EXECUTE exporter_alter;
DEALLOCATE PREPARE exporter_alter;

GRANT PROCESS, REPLICATION CLIENT, SELECT
  ON *.* TO '${MYSQL_EXPORTER_USER}'@'%';
FLUSH PRIVILEGES;
SQL

echo "init: mysqld-exporter user '${MYSQL_EXPORTER_USER}' created"
