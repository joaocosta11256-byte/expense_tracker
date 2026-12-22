module Authentication
  extend ActiveSupport::Concern

  class StaleCredentials < StandardError; end

  # The session is a 4 KB cookie, shared with the two-factor steps. Counted in bytes of JSON, where "&" takes six.
  RETURN_ADDRESS_LIMIT = 1000

  included do
    rescue_from(StaleCredentials) { redirect_to new_session_path, alert: "Please sign in again." }
    before_action :require_authentication
    helper_method :authenticated?
  end

  class_methods do
    def allow_unauthenticated_access(**options)
      skip_before_action :require_authentication, **options
    end
  end

  private
    def authenticated?
      resume_session
    end

    def require_authentication
      resume_session || request_authentication
    end

    def resume_session
      Current.session ||= find_session_by_cookie
    end

    def find_session_by_cookie
      session = Session.find_by(id: cookies.signed[:session_id]) if cookies.signed[:session_id]
      return unless session

      # 2FA is mandatory: a session from before it was set up (or required) doesn't count
      if session.expired? || !session.user.two_factor_enabled?
        session.destroy
        cookies.delete(:session_id)
        nil
      else
        session.record_activity
        session
      end
    end

    def request_authentication
      # Only pages: coming back is always a GET, and the address of a form may not answer one
      remember_return_address if request.get? || request.head?
      redirect_to new_session_path
    end

    def remember_return_address
      session[:return_to_after_authenticating] = (request.url if request.url.to_json.bytesize <= RETURN_ADDRESS_LIMIT)
    end

    def normalized_email_param
      email_address = params[:email_address]
      email_address.is_a?(String) ? email_address.strip.downcase : ""
    end

    def redirect_signed_in_user
      redirect_to root_path if authenticated?
    end

    def after_authentication_url
      session.delete(:return_to_after_authenticating) || root_url
    end

    def start_new_session_for(user)
      rotate_csp_nonce
      create_session_record(user).tap do |session|
        Current.session = session
        cookies.signed[:session_id] = {
          value: session.id, httponly: true, same_site: :lax,
          secure: Rails.env.production?, expires: Session::ABSOLUTE_TIMEOUT.from_now
        }
      end
    end

    # `user` holds the credentials that were checked. If they changed since then, this session would
    # outlive the password reset or the new authenticator that was meant to end it.
    def create_session_record(user)
      checked = user.credentials_stamp
      user.with_lock do
        raise StaleCredentials unless user.credentials_stamp == checked

        user.sessions.expired.delete_all
        user.touch(:last_signed_in_at)
        user.sessions.create!(user_agent: request.user_agent, ip_address: request.remote_ip)
      end
    end

    def terminate_session
      Current.session.destroy
      cookies.delete(:session_id)
      rotate_csp_nonce
    end

    # A new nonce whenever the signed-in user changes, so one can't outlive the session it was issued in
    def rotate_csp_nonce
      request.session.delete(:csp_nonce)
    end
end
