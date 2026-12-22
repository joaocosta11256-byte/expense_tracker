# Carries freshly made recovery codes to the page that shows them, once
module NewRecoveryCodes
  extend ActiveSupport::Concern

  private
    # The browser's cookie outlives a sign out, so the codes only count in the session they were made in.
    # Call it after start_new_session_for, never before.
    def keep_new_recovery_codes(codes)
      session[:new_recovery_codes] = { "session_id" => Current.session.id, "codes" => codes }
    end

    def take_new_recovery_codes
      kept = session.delete(:new_recovery_codes)
      kept["codes"] if kept.is_a?(Hash) && kept["session_id"] == Current.session.id
    end
end
