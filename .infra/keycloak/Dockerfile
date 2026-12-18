# check=skip=InvalidDefaultArgInFrom
# The Keycloak of Coupée: the Keycloak the operator of the cluster runs, with the login themes of Coupée (themes/),
# built ahead for PostgreSQL so that it starts optimized (spec.startOptimized of the Keycloak resource).
#
# KEYCLOAK_VERSION is the variable of the organisation, the version of the operator: an image of another version would
# not match what the operator expects.
ARG KEYCLOAK_VERSION

FROM quay.io/keycloak/keycloak:${KEYCLOAK_VERSION} AS builder

# The build options the operator starts Keycloak with: a different one would make Keycloak rebuild at each start.
ENV KC_DB=postgres
ENV KC_HEALTH_ENABLED=true

COPY themes/ /opt/keycloak/themes/
RUN /opt/keycloak/bin/kc.sh build

FROM quay.io/keycloak/keycloak:${KEYCLOAK_VERSION}

LABEL org.opencontainers.image.source="https://github.com/CDV-Ardennes/Coupee"

COPY --from=builder /opt/keycloak/ /opt/keycloak/
