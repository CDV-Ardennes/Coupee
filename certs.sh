#!/usr/bin/env sh
# Issue, with the mkcert CA of this machine, the certificate the op container serves for every host of the stack.
#
# Writes var/certs/ (ignored by git):
#   cert.pem  the certificate, for every name in HOSTS
#   key.pem   its private key
#   root.pem  a copy of the mkcert root (its key never leaves "mkcert -CAROOT"), for clients that do not trust it,
#             such as "beffroi-tui register ... --cafile var/certs/root.pem"
#
# compose.yaml mounts the directory on /stack-certificate and hands Caddy the pair through
# CADDY_SERVER_EXTRA_DIRECTIVES and CADDY_ADMINISTRATION_EXTRA_DIRECTIVES.
#
# Idempotent: re-issues only when a file is missing, the mkcert root changed, the host list changed, or the
# certificate expires within RENEWAL_DAYS. "--force" re-issues anyway.
set -eu

cd "$(dirname "$0")"

DIRECTORY=var/certs
RENEWAL_DAYS=30
# The process of the image serves as www-data: it must read the key through the bind mount.
CONTAINER_UID=33
HOSTS="${SERVER_NAME:-op.localhost} ${ADMINISTRATION_SERVER_NAME:-admin.op.localhost} ${MTLS_SERVER_NAME:-mtls.op.localhost}"

command -v mkcert >/dev/null 2>&1 || { echo "mkcert not found in PATH" >&2; exit 1; }
command -v openssl >/dev/null 2>&1 || { echo "openssl not found in PATH" >&2; exit 1; }

CAROOT="$(mkcert -CAROOT)"
if [ ! -f "${CAROOT}/rootCA.pem" ] || [ ! -f "${CAROOT}/rootCA-key.pem" ]; then
	echo "No mkcert CA in ${CAROOT}: run \"mkcert -install\" first." >&2
	exit 1
fi

is_current() {
	[ -f "${DIRECTORY}/cert.pem" ] && [ -f "${DIRECTORY}/key.pem" ] && [ -f "${DIRECTORY}/root.pem" ] || return 1
	cmp -s "${DIRECTORY}/root.pem" "${CAROOT}/rootCA.pem" || return 1
	openssl x509 -checkend $((RENEWAL_DAYS * 86400)) -noout -in "${DIRECTORY}/cert.pem" >/dev/null || return 1
	covered="$(openssl x509 -noout -ext subjectAltName -in "${DIRECTORY}/cert.pem" | tail -n +2 | tr ',' '\n' | sed 's/^ *DNS://' | sort | tr '\n' ' ')"
	expected="$(printf '%s\n' ${HOSTS} | sort | tr '\n' ' ')"
	[ "${covered}" = "${expected}" ]
}

if [ "${1:-}" != "--force" ] && is_current; then
	echo "${DIRECTORY}/cert.pem is current for: ${HOSTS}"
else
	mkdir -p "${DIRECTORY}"
	# shellcheck disable=SC2086 # HOSTS is a list of names
	mkcert -cert-file "${DIRECTORY}/cert.pem" -key-file "${DIRECTORY}/key.pem" ${HOSTS}
	cp "${CAROOT}/rootCA.pem" "${DIRECTORY}/root.pem"
	echo "Issued ${DIRECTORY}/cert.pem for: ${HOSTS}"
	echo "Recreate op to serve it: docker compose up -d --force-recreate op"
fi

# The key stays 0600 for every user of this machine but its owner and the uid the container serves as.
chmod 0700 "${DIRECTORY}"
chmod 0600 "${DIRECTORY}/key.pem"
chmod 0644 "${DIRECTORY}/cert.pem" "${DIRECTORY}/root.pem"
if command -v setfacl >/dev/null 2>&1; then
	setfacl -m "u:${CONTAINER_UID}:x" "${DIRECTORY}"
	setfacl -m "u:${CONTAINER_UID}:r" "${DIRECTORY}/key.pem" "${DIRECTORY}/cert.pem" "${DIRECTORY}/root.pem"
else
	echo "setfacl not found: opening ${DIRECTORY} to every user of this machine so that uid ${CONTAINER_UID} reads the key." >&2
	chmod 0755 "${DIRECTORY}"
	chmod 0644 "${DIRECTORY}/key.pem"
fi
