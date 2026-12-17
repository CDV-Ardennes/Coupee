# Coupée

The OpenID provider of CDV Ardennes, https://coupee.cdv-ardennes.fr, deployed from this chart by
`.github/workflows/deploy-coupee.yml` on each push to `main` that changes it. Its only values are its secrets (`values.yaml`): every other change is a commit.

## Secrets of the environment `prod`

Drawn **once**, by hand, then stored in two places: the environment `prod` of the repository, and an escrow
outside GitHub (the password manager of the association). GitHub secrets cannot be read back, and the first two
cannot be drawn again: a new `KMS_KEY` or `DATA_KEY_SECRETS` leaves every key and every personal datum unreadable for
good. The workflow hands them to Helm in a file and never draws one; the chart checks each one and refuses to render
when one is missing or malformed. The chart writes the Secrets `coupee` and `coupee-db-runtime` from them; the
release keeps its values in its revisions, of which the workflow keeps three (`--history-max 3`).

| Secret | Draw it with | What it is |
|---|---|---|
| `KMS_KEY` | `head -c 32 /dev/urandom \| basenc --base64url \| tr -d '='` | The master key that seals the keys of the tenant and the data keys |
| `DATA_KEY_SECRETS` | `printf '["%s"]' "$(openssl rand -hex 32)"` | Binds the data keys to their rows. Rotated by listing the new one first, then `beffroi:data-keys:rewrap` |
| `APP_SECRET` | `openssl rand -hex 32` | The secret of the kernel (CSRF, signed links) |
| `DB_RUNTIME_PASSWORD` | `openssl rand -hex 24` | The role the processes connect as. Can be changed: CloudNativePG reloads it |
| `MAILER_DSN` | the SMTP transport, as `smtp://user:pass@host:587` | The mails of the provider |

The organisation already holds `OCI_USER_OCID`, `OCI_FINGERPRINT`, `OCI_TENANCY_OCID`, `OCI_REGION`, `OCI_API_KEY`
and `OKE_KUBECONFIG`.

## After the first deploy

`helm status coupee -n coupee` prints the runbook of the first administrator and of the clients (`NOTES.txt`):
a passkey only, the enrolment link handed to the person, one single-use initial access token per application.

## What a restore needs

The escrowed secrets, a backup of the database `coupee-db` (CloudNativePG) and of the volume `coupee-state` (Longhorn:
the sealed keys). Neither backup is set up yet.
