#!/usr/bin/env sh
# The local stack only: the master key of the file KMS (Kubernetes reads it from a Secret instead), then the
# provisioning the Helm chart runs before every start of the server, then a local administrator. Safe to run again.
set -eu
umask 077

mkdir -p /app/var/kms
chmod 700 /app/var/kms
if [ ! -e /app/var/kms/beffroi-default.key ]; then
  head -c 32 /dev/urandom > /app/var/kms/beffroi-default.key
fi

sh /provision/provision.sh

if ! php bin/console beffroi:user:show admin >/dev/null 2>&1; then
  php bin/console beffroi:user:create admin --email=admin@example.com --email-verified
  echo 'This password must be changed' | php bin/console beffroi:user:set-password admin --password-stdin
fi
php bin/console beffroi:group:add-member administrators admin >/dev/null 2>&1 || echo '"admin" is a member of "administrators" already.'
