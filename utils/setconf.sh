#!/usr/bin/env bash

set -e
cd "$(dirname "$0")"

TITLE='Sitegen configuration setup'
VERSION=0.04
DESCRIPTION='Create default configuration files'

printf '%s\n%s v%s\n' "$TITLE" "$DESCRIPTION" "$VERSION"

setconf() {
	local conf=$1
	if [[ -e "$conf" || -L "$conf" ]]; then
		echo "Keeping existing file [$conf]"
	else
		echo "Creating [$conf]"
		cat > "$conf"
	fi
}

mkdir -p ../db ../public/downloads tmp dump
setconf cron.log </dev/null

setconf site.env <<'EOF'
SITE_NAME=sitegen
SITE_URL=http://localhost
SITE_PORT=3000
HTML_STATIC=../public
CRONFILE=./tmp/cron.txt
DATABASE=../db/sitegen.sql
DB_DATA=./dump/dump.sql
DB_DUMP=0
GIT_PULL=0
EOF

source ./site.env
if [[ ! $SITE_NAME =~ ^[a-zA-Z0-9_]+$ ]]; then
	echo "Invalid SITE_NAME in site.env" >&2
	exit 1
fi

# The application runs from the project root, siteup.sh runs from utils/.
setconf ../sitegen.conf <<EOF
{
	dsn => "dbi:SQLite:dbname=db/sitegen.sql",
	dbuser => "dbuser",
	dbpassword => "dbpass",
	prefix => "site_",
	sitename => "$SITE_NAME",
	mode => "development",
	secrets => "somesecretword",
	login => "admin",
	pass => "sitegen",
	downloads => "public/downloads/",
	update => "utils/tmp/cron.txt",
	static => "public/",
	static_extension => ".html",
	url => "http://localhost",
	log_upd => "utils/cron.log",
	api_token => "",
}
EOF

setconf ../db/schema.sql <<EOF
CREATE TABLE site_${SITE_NAME} (url text, meta text, content text);
CREATE TABLE site_${SITE_NAME}_book (id integer primary key autoincrement, call text, cdate datetime, read integer default 0, notify integer default 0);
EOF

setconf ../.crontab <<EOF
#$TITLE
#$DESCRIPTION
* * * * * bash "$PWD/siteup.sh" "$PWD" > "$PWD/cron.log"
EOF
