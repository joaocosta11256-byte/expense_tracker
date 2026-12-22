# Keys for Active Record Encryption (it protects the 2FA secrets and pending statements).
#
# Development and test derive them from the app's local secret_key_base, which Rails creates
# at random per machine in tmp/local_secret.txt (gitignored). No keys live in the repo and a
# fresh clone needs no setup. Production reads real keys from credentials and refuses to boot
# without them (except during the Docker asset build, which runs without credentials).
if Rails.env.local?
  key_generator = Rails.application.key_generator
  derive = ->(purpose) { key_generator.generate_key("active_record_encryption/#{purpose}", 32).unpack1("H*") }

  ActiveRecord::Encryption.configure(
    primary_key: derive.("primary_key"),
    deterministic_key: derive.("deterministic_key"),
    key_derivation_salt: derive.("key_derivation_salt")
  )
elsif Rails.env.production? && !ENV["SECRET_KEY_BASE_DUMMY"]
  missing = %i[primary_key deterministic_key key_derivation_salt].reject do |key|
    Rails.application.credentials.dig(:active_record_encryption, key).present?
  end
  raise "Missing Active Record encryption credentials: #{missing.join(', ')}" if missing.any?
end
