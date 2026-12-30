# Version of Keycloak: keycloakVersion of the chart, where it is written. Also the operator of minikube.
KEYCLOAK_VERSION ?= $(shell sed -n 's/^keycloakVersion: *//p' .infra/helm/values.yaml)

# The Keycloak image of Coupée (.infra/keycloak): the image of the CI, with the tag "dev", built by the Docker of the host
# and loaded into minikube (whatever its container runtime), never pushed. The tag doesn't change with the themes: keycloak_reload restarts Keycloak on a new build.
KEYCLOAK_IMAGE_REPOSITORY ?= ghcr.io/cdv-ardennes/coupee
KEYCLOAK_IMAGE_TAG ?= dev
# The preview of the themes (theme_preview: login and account console), outside of minikube.
THEME_PREVIEW_PORT ?= 8181
# The Google login of the preview: GOOGLE_AUTH_CLIENT_ID and GOOGLE_AUTH_CLIENT_SECRET from the environment, when set
# (the OAuth client then needs the redirect URI http://localhost:8181/realms/coupee/broker/google/endpoint). Without
# them, the button shows and Google refuses the login.
# Mailpit of the preview: catches the emails of the sign up (the check of the address).
THEME_PREVIEW_MAIL_PORT ?= 8182
THEME_PREVIEW_AUTH = http://localhost:$(THEME_PREVIEW_PORT)/realms/coupee/protocol/openid-connect/auth?response_type=code&scope=openid&redirect_uri=http://localhost:$(THEME_PREVIEW_PORT)/&code_challenge=abcdefghijklmnopqrstuvwxyz0123456789ABCDEFG&code_challenge_method=S256&client_id=

.PHONY: start_minikube
start_minikube:
	minikube start \
		--extra-config=apiserver.service-node-port-range=1-65535 \
		--static-ip=192.168.49.2 \
		--cpus=4 \
		--memory=4096

.PHONY: prepare_minikube
prepare_minikube:
	@mkdir -p .infra/traefik/tls
	@test -f .infra/traefik/tls/tls.crt  || mkcert -cert-file=.infra/traefik/tls/tls.crt -key-file=.infra/traefik/tls/tls.key *.minikube
	@kubectl apply -f https://github.com/kubernetes-sigs/gateway-api/releases/download/v1.6.1/standard-install.yaml
	@kubectl get namespace coupee || kubectl create namespace coupee
	@kubectl get namespace traefik || kubectl create namespace traefik
	@kubectl get secret --namespace traefik local-selfsigned-tls || kubectl create secret tls local-selfsigned-tls --cert=.infra/traefik/tls/tls.crt --key=.infra/traefik/tls/tls.key --namespace traefik
	@helm repo add traefik https://traefik.github.io/charts
	@helm repo add cnpg https://cloudnative-pg.github.io/charts
	@helm repo update
	@helm upgrade --install cnpg cnpg/cloudnative-pg --namespace cnpg-system --create-namespace --wait
	@helm upgrade --install traefik traefik/traefik --namespace traefik --values ./.infra/traefik/values.yaml --wait
	@helm upgrade --install keycloak-operator oci://quay.io/keycloak/keycloak-operator-helm --version $(KEYCLOAK_VERSION) --namespace keycloak-operator --create-namespace

.PHONY: keycloak_image
keycloak_image:
	@docker build --build-arg KEYCLOAK_VERSION=$(KEYCLOAK_VERSION) -t $(KEYCLOAK_IMAGE_REPOSITORY):$(KEYCLOAK_IMAGE_TAG) .infra/keycloak
	@minikube image load --overwrite $(KEYCLOAK_IMAGE_REPOSITORY):$(KEYCLOAK_IMAGE_TAG)

.PHONY: helm_up
helm_up: keycloak_image
	@helm dependency build ./.infra/helm
	@helm upgrade --install coupee ./.infra/helm --namespace coupee --create-namespace --set-string keycloakVersion=$(KEYCLOAK_VERSION) --set-string keycloak.image.repository=$(KEYCLOAK_IMAGE_REPOSITORY) --set-string keycloak.image.tag=$(KEYCLOAK_IMAGE_TAG) --set-string keycloak.image.pullPolicy=Never --wait --timeout 10m --force-conflicts

# Rebuilds the image and restarts Keycloak on it (the operator recreates the pod), after a change of a theme.
.PHONY: keycloak_reload
keycloak_reload: keycloak_image
	@kubectl delete pod --namespace coupee --selector app=keycloak,app.kubernetes.io/instance=coupee --ignore-not-found
	@kubectl wait --namespace coupee --for=condition=Ready pod --selector app=keycloak,app.kubernetes.io/instance=coupee --timeout 5m

.PHONY: helm_down
helm_down:
	@helm uninstall coupee --ignore-not-found --namespace coupee
	@kubectl delete namespace coupee --ignore-not-found

.PHONY: clean
clean: helm_down
	@minikube stop
	@rm -rf .infra/traefik/tls

.PHONY: run
run: start_minikube prepare_minikube helm_up

.PHONY: keycloak_admin_password
keycloak_admin_password:
	@kubectl get secret --namespace coupee coupee-admin -o jsonpath='{.data.username}' | base64 --decode
	@echo
	@kubectl get secret --namespace coupee coupee-admin -o jsonpath='{.data.password}' | base64 --decode

.PHONY: oidc_client_secrets
oidc_client_secrets:
	@kubectl get secret --namespace coupee coupee-oidc-clients -o go-template='{{range $$k, $$v := .data}}{{$$k}}={{$$v | base64decode}}{{"\n"}}{{end}}'

# A Keycloak in Docker with the themes mounted and the preview realm (.infra/keycloak/preview-realm.json): a change of a
# template, a stylesheet or a message shows on reload. The user preview / preview logs in.
.PHONY: theme_preview
theme_preview:
	@docker rm -f coupee-theme-preview coupee-theme-preview-mail > /dev/null 2>&1 || true
	@docker network create coupee-theme-preview > /dev/null 2>&1 || true
	@docker run -d --name coupee-theme-preview-mail --network coupee-theme-preview -p $(THEME_PREVIEW_MAIL_PORT):8025 \
		docker.io/axllent/mailpit > /dev/null
	@docker run -d --name coupee-theme-preview --network coupee-theme-preview -p $(THEME_PREVIEW_PORT):8080 \
		-v "$(CURDIR)/.infra/keycloak/themes:/opt/keycloak/themes:ro" \
		-v "$(CURDIR)/.infra/keycloak/preview-realm.json:/opt/keycloak/data/import/coupee.json:ro" \
		-e KC_BOOTSTRAP_ADMIN_USERNAME=admin -e KC_BOOTSTRAP_ADMIN_PASSWORD=admin \
		-e GOOGLE_AUTH_CLIENT_ID -e GOOGLE_AUTH_CLIENT_SECRET \
		quay.io/keycloak/keycloak:$(KEYCLOAK_VERSION) start-dev --import-realm > /dev/null
	@until curl -sf -o /dev/null http://localhost:$(THEME_PREVIEW_PORT)/realms/coupee; do sleep 2; done
	@echo "Bosco:      $(THEME_PREVIEW_AUTH)bosco"
	@echo "Layline:    $(THEME_PREVIEW_AUTH)layline"
	@echo "Benevolio:  $(THEME_PREVIEW_AUTH)benevolio"
	@echo "Sillage:    $(THEME_PREVIEW_AUTH)sillage"
	@echo "Branle-bas: $(THEME_PREVIEW_AUTH)branle-bas"
	@echo "Coupée:     http://localhost:$(THEME_PREVIEW_PORT)/realms/coupee/account"
	@echo "Emails:     http://localhost:$(THEME_PREVIEW_MAIL_PORT)"

.PHONY: theme_preview_stop
theme_preview_stop:
	@docker rm -f coupee-theme-preview coupee-theme-preview-mail > /dev/null 2>&1 || true
	@docker network rm coupee-theme-preview > /dev/null 2>&1 || true
