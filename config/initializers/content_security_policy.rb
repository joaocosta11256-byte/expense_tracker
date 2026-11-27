# Be sure to restart your server when you modify this file.
# See the Securing Rails Applications Guide for more information:
# https://guides.rubyonrails.org/security.html#content-security-policy-header

Rails.application.configure do
  config.content_security_policy do |policy|
    policy.default_src     :self
    policy.font_src        :self, :data
    policy.img_src         :self, :data
    policy.object_src      :none
    policy.script_src      :self
    # Chartkick and the budget bars use inline style attributes; injected CSS can't run code,
    # so script-src stays strict and that is what blocks XSS.
    policy.style_src       :self, :unsafe_inline
    policy.connect_src     :self
    policy.base_uri        :self
    policy.form_action     :self
    policy.frame_ancestors :none
  end

  # The importmap, Chartkick and web-console scripts get this nonce automatically.
  # Kept in the (encrypted) session rather than derived from session.id, which is nil on a
  # visitor's first request; stable per session so Turbo doesn't see the tracked head change.
  config.content_security_policy_nonce_generator = ->(request) { request.session[:csp_nonce] ||= SecureRandom.base64(16) }
  config.content_security_policy_nonce_directives = %w[script-src]
  config.content_security_policy_nonce_auto = true
end
