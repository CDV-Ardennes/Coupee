<#--
  Coupée: "check your inbox", after the sign up. A copy of keycloak.v2/login/login-verify-email.ftl (Keycloak 26.8.3):
  the address in bold, what to do next, and the resend as a button instead of the "Click here" sentence. The branch
  of an action asked by an app (isAppInitiatedAction) is unchanged. Update it from the new keycloak.v2 template on a
  Keycloak upgrade.
-->
<#import "template.ftl" as layout>
<#import "buttons.ftl" as buttons>
<#-- The warning "You need to verify your email" says what the page says: only the other messages show (the wait before
     sending again). -->
<@layout.registrationLayout displayMessage=!(message?has_content && message.summary == msg("verifyEmailMessage")); section>
<!-- template: login-verify-email.ftl -->
    <#if section = "header">
        ${msg("emailVerifyTitle")}
    <#elseif section = "form">
        <#if verifyEmail??>
            <p class="instruction">${msg("coupeeVerifySent")} <strong class="login__email">${verifyEmail}</strong>.</p>
            <p class="instruction">${msg("coupeeVerifyNext")}</p>
        <#else>
            <p class="instruction">${msg("emailVerifyInstruction4",user.email)}</p>
        </#if>
        <#if isAppInitiatedAction??>
            <form id="kc-verify-email-form" class="${properties.kcFormClass!}" action="${url.loginAction}" method="post">
                <@buttons.actionGroup horizontal=true>
                    <#if verifyEmail??>
                        <@buttons.button id="kc-resend" label="emailVerifyResend" type="secondary"/>
                    <#else>
                        <@buttons.button id="kc-send" label="emailVerifySend"/>
                    </#if>
                    <@buttons.button id="kc-cancel" label="doCancel" type="secondary" name="cancel-aia" value="true"/>
                </@buttons.actionGroup>
            </form>
        <#else>
            <#-- Opening the action URL again sends the email again. -->
            <p class="instruction login__hint">${msg("emailVerifyInstruction2")}</p>
            <@buttons.actionGroup>
                <@buttons.buttonLink id="kc-resend" href=url.loginAction label="emailVerifyResend"/>
            </@buttons.actionGroup>
        </#if>
    </#if>
</@layout.registrationLayout>
