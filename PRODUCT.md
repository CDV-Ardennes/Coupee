# Product

<!-- impeccable:product-schema 1 -->

## Platform

web

## Users

Members of the sailing clubs who use the apps of CDV Voile Ardennes:
- **Bosco:** the people who manage the equipment of an association.
- **Layline:** sailing referees.
- **Sillage:** a mobile app (Expo) and its back-office.
- **Benevolio:** the volunteers of the CVVFCM.
- **Branle-bas:** the members of an association, who share offers (seats in a car, a place on a boat) and answer its calls for volunteers.

One person can use several of these apps. Coupée gives them one account for all of them: they sign in once, and are signed in to the other apps.

They meet Coupée only at the moment of signing in (or recovering access), on the way into an app, often on a phone. Their job there is to get into the app, not to manage an account.

## Product Purpose

Coupée is the single sign-on of the CDV Voile Ardennes apps: one Keycloak realm (`coupee`) that authenticates Bosco, Layline, Sillage, Branle-bas and Benevolio through OpenID Connect. It exists so that a club member has one account across the apps instead of one per app.

Success: a member signs in without thinking about Coupée, on the page of the app they came for, and moves between apps without signing in again.

## Positioning

Coupée is not a product users choose or learn. Its name is not hidden, but users don't see it: every login page wears the identity of the app being signed into. Only the fallback page, when no app is known, shows "Coupée".

## Operating Context

- **Entry point:** each app redirects to Coupée to sign in (authorization code flow with PKCE, confidential clients), then Coupée sends the user back to `<app>/oidc/check` (Benevolio: also `<app>/a/*`). The Sillage mobile app is a public client (`sillage-app`, PKCE, no secret) that comes back to `fr.cdvardennes.sillage://`; its access tokens carry `sillage` in `aud`, for the Sillage API.
- **Pages users see:** sign-in, errors, and later account recovery and registration. The root of Coupée opens the account console ("Mon compte"): profile, password, devices, linked accounts. Emails from Coupée go through the realm's SMTP server.
- **Apps and their hosts:** Bosco (bosco.cdv-ardennes.fr), Layline (layline.cdv-ardennes.fr), Sillage (sillage.cdv-ardennes.fr), Branle-bas (branle-bas.cdv-ardennes.fr), Benevolio (benevolat.cvvfcm.fr).
- **Hosting:** Coupée runs at coupee.cdv-ardennes.fr, on the club's Kubernetes cluster (Oracle OKE, ARM64), as a Keycloak managed by the Keycloak operator.

## Capabilities and Constraints

- **Engine:** Keycloak 26 (the version is `keycloakVersion` in `.infra/helm/values.yaml`, raised by Renovate).
- **Login pages:** a Keycloak login theme: FreeMarker templates on top of `keycloak.v2`, with PatternFly 5 underneath. Theme sources are in `.infra/keycloak/themes`, shipped in the Coupée image `ghcr.io/cdv-ardennes/coupee`.
- **One theme per app:** a base theme `coupee`, and one child theme per app (`coupee-<app>`) selected by the client's `login_theme`. Only three things change from one app to another:
  - the tag image on the left;
  - the name and baseline;
  - the footer links and copyright.
- **Account console:** the same theme `coupee`, on top of `keycloak.v3`: CSS, logo and messages only, no template and no React code. Keycloak has one account theme per realm, so it shows "Coupée", not an app.
- **Language:** French only.
- **Registration:** self-registration is off for now and will be enabled later. How accounts are created until then is undecided.
- **Password reset:** off in the realm for now, although the mailer is configured.
- **Content still to confirm:** the Layline, Benevolio and Branle-bas tag images, baselines, footer links and copyright are placeholders.

## Brand Commitments

- **Visual reference:** the login pages follow the login of Bosco (https://bosco.cdv-ardennes.fr/login): a navy panel with the app's tag, the form on a plate, and the footer on navy.
- **Each app keeps its own brand:** name, baseline, image. Bosco's name ends with a red full stop; the other apps don't take it.
- **Credit:** CDV Voile Ardennes develops and distributes the apps, with the credit "Proposé par CDV Voile Ardennes".
- **Benevolio exception (inferred, to confirm):** Benevolio belongs to the CVVFCM, so its page carries no CDV credit.
- **Voice:** French, plain and short, like Bosco's ("Connexion", "Adresse e-mail", "Se connecter").

## Evidence on Hand

- **Bosco:**
  - login template and styles in `~/Sites/bosco` (`templates/security/login.html.twig`, `assets/styles/`);
  - tag image `assets/images/login-tags.svg`;
  - CDV Voile Ardennes logo `assets/images/cdv-voile-ardennes-light.svg`.
- **Layline:** `~/Sites/layline/assets/images/{voile,houle}.svg` (placeholders, not drawn for the login).
- **Benevolio:** `~/Sites/benevolio/assets/images/brand/mark.svg` (placeholder).
- **Sillage:** its logo, `mobile/assets/images/logo.svg` in `~/Sites/sillage`: always white and flat (its `DESIGN.md`), so its theme places it clear of the text (`css/sillage.css`).
- **Branle-bas:** no logo yet; its tag, a ship's bell, was drawn here for the login (placeholder).
- **Not on hand:** no user research, statistics or testimonials. Don't invent any.

## Product Principles

- **The app comes first:** the user is signing in to Bosco, Layline or Benevolio, never to "Coupée". Every page shows the app they came from.
- **One account, quiet:** single sign-on works without explanation. Coupée never asks the user to understand it.
- **Same page, three differences:** a new app gets its own tag, name, baseline and footer, and nothing else changes.
- **Follow Keycloak:** keep the pages of `keycloak.v2` working, restyle them rather than replace them, so that Keycloak upgrades stay simple.

## Accessibility & Inclusion

- **Inherited from Bosco:**
  - text contrast of at least 4.5:1 (WCAG 1.4.3);
  - touch targets of at least 44 px;
  - a visible focus ring;
  - a skip link;
  - light and dark modes that follow the device.
- **Small screens:** many users sign in on a phone, so the pages are designed for small screens first.
