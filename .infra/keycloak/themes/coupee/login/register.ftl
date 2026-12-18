<#--
  Coupée: the sign up, in the style of the login. A copy of keycloak.v2/login/register.ftl (Keycloak 26.8.3): the
  fields of the user profile (email, first name, last name: the email is the username) then the password, and one
  button, then the identity providers (Google) like on the login. The link back to the login is under the bib
  (template.ftl), like the one to sign up under the login. Update it from the new keycloak.v2 template on a Keycloak
  upgrade.
-->
<#import "template.ftl" as layout>
<#import "field.ftl" as field>
<#import "buttons.ftl" as buttons>
<#import "user-profile-commons.ftl" as userProfileCommons>
<#import "register-commons.ftl" as registerCommons>
<#import "password-validation.ftl" as validator>
<#import "social-providers.ftl" as identityProviders>
<@layout.registrationLayout displayMessage=messagesPerField.exists('global'); section>
<!-- template: register.ftl -->

    <#if section = "header">
        <#if messageHeader??>
            ${msg(messageHeader)}
        <#else>
            ${msg("registerTitle")}
        </#if>
    <#elseif section = "form">
        <form id="kc-register-form" class="${properties.kcFormClass!}" action="${url.registrationAction}" method="post" novalidate="novalidate">
            <@userProfileCommons.userProfileFormFields; callback, attribute></@userProfileCommons.userProfileFormFields>

            <#-- The password after the name, not under the email: who you are, then how you log in. -->
            <#if passwordRequired??>
                <@field.password name="password" required=true label=msg("password") autocomplete="new-password" />
                <@field.password name="password-confirm" required=true label=msg("passwordConfirm") autocomplete="new-password" />
            </#if>

            <@registerCommons.termsAcceptance/>

            <#if recaptchaRequired?? && (recaptchaVisible!false)>
                <div class="form-group">
                    <div class="${properties.kcInputWrapperClass!}">
                        <div class="g-recaptcha" data-size="compact" data-sitekey="${recaptchaSiteKey}" data-action="${recaptchaAction}"></div>
                    </div>
                </div>
            </#if>

            <#if recaptchaRequired?? && !(recaptchaVisible!false)>
                <script>
                    function onSubmitRecaptcha(token) {
                        document.getElementById("kc-register-form").requestSubmit();
                    }
                </script>
                <div id="kc-form-buttons" class="${properties.kcFormButtonsClass!}">
                    <button class="${properties.kcButtonClass!} ${properties.kcButtonPrimaryClass!} ${properties.kcButtonBlockClass!} ${properties.kcButtonLargeClass!} g-recaptcha"
                            data-sitekey="${recaptchaSiteKey}" data-callback="onSubmitRecaptcha" data-action="${recaptchaAction}" type="submit" id="kc-submit">
                        ${msg("doRegister")}
                    </button>
                </div>
            <#else>
                <#-- The button of the login (buttons.loginButton). -->
                <@buttons.actionGroup>
                    <@buttons.button id="kc-submit" label="doRegister" />
                </@buttons.actionGroup>
            </#if>

            <#-- What the sign up accepts, at the moment of the sign up (RGPD, article 13). -->
            <p class="login__legal">${kcSanitize(msg("coupeeRegisterLegal", url.resourcesPath + "/legal/conditions-utilisation.html", url.resourcesPath + "/legal/confidentialite.html"))?no_esc}</p>
        </form>

        <#if passwordRequired??>
            <@validator.templates/>
            <@validator.script field="password"/>
        </#if>
    <#-- "Continuer avec Google" under the form, like on the login (login.ftl): a Google login creates the account. -->
    <#elseif section = "socialProviders">
        <#if social?? && social.providers?? && social.providers?has_content>
            <@identityProviders.show social=social/>
        </#if>
    </#if>
</@layout.registrationLayout>
