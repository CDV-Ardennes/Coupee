#!/bin/sh
# Provisions the tenant before the server starts: what the entrypoint of the image does for "frankenphp" (migrate as
# the owner of the tables, grant the runtime role, write the row of the tenant), then what nothing does by itself: the
# keys of the tenant, MESSAGE-SEAL first (every other key announces itself on a transport, which seals with it), and
# the group that administers the tenant.
#
# Idempotent: every step leaves alone what is there already, so it runs at every start of the server, under a lock in
# the directory of the keys so that two servers starting at once never draw two keys for one algorithm. The local
# stack (compose.yaml, init-tenant.sh) runs it too.
#
# Reads DATABASE_URL (the runtime role) and BEFFROI_MIGRATIONS_DATABASE_URL (the owner of the tables, optional).
set -eu

cd /app

console() {
	php bin/console --no-interaction "$@"
}

as_the_owner() {
	if [ -n "${BEFFROI_MIGRATIONS_DATABASE_URL:-}" ]; then
		env -u DATABASE_URL_FILE DATABASE_URL="${BEFFROI_MIGRATIONS_DATABASE_URL}" "$@"
	else
		"$@"
	fi
}

role_of() {
	printf '%s' "$1" | php -r 'echo rawurldecode((string) parse_url((string) stream_get_contents(STDIN), PHP_URL_USER));'
}

echo "Waiting for the database..."
# Five minutes: on the first install, CloudNativePG bootstraps the cluster while this waits.
attempts=150
until console dbal:run-sql -q 'SELECT 1' >/dev/null 2>&1; do
	attempts=$((attempts - 1))
	if [ "${attempts}" -le 0 ]; then
		console dbal:run-sql -q 'SELECT 1'
		exit 1
	fi
	sleep 2
done

exec 9>/app/var/keys/.provision.lock
flock 9

as_the_owner php bin/console --no-interaction doctrine:migrations:migrate --all-or-nothing

runtime_role="$(role_of "${DATABASE_URL:-}")"
owner_role="$(role_of "${BEFFROI_MIGRATIONS_DATABASE_URL:-}")"
if [ -n "${runtime_role}" ] && [ -n "${owner_role}" ] && [ "${runtime_role}" != "${owner_role}" ]; then
	as_the_owner php bin/console --no-interaction beffroi:database:grant "${runtime_role}"
fi

console beffroi:tenant:synchronize

published="$(console beffroi:keys:list --no-ansi | tr -s ' \n' ' ')"
for algorithm in MESSAGE-SEAL RS256 ES256 ECDH-ES+A256KW VAPID SAML-SIGNING; do
	case "${published}" in
		*"Algorithm ${algorithm} "*) echo "A ${algorithm} key is there already." ;;
		*) console beffroi:keys:generate --algorithm="${algorithm}" ;;
	esac
done

if output="$(console beffroi:group:create administrators 2>&1)"; then
	echo 'Created the group "administrators".'
else
	case "${output}" in
		*"already exists"*) echo 'The group "administrators" is there already.' ;;
		*) printf '%s\n' "${output}" >&2; exit 1 ;;
	esac
fi

echo "The tenant is provisioned."
