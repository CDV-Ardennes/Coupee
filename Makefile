# Version of Keycloak: of the operator on minikube, and of keycloak-config-cli (keycloakVersion in the chart).
KEYCLOAK_VERSION ?= 26.8.3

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

.PHONY: helm_up
helm_up:
	@helm dependency build ./.infra/helm
	@helm upgrade --install coupee ./.infra/helm --namespace coupee --create-namespace --set-string keycloakVersion=$(KEYCLOAK_VERSION) --wait --timeout 10m --force-conflicts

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
