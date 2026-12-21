ENV["RAILS_ENV"] ||= "test"
require_relative "../config/environment"
require "rails/test_help"
require_relative "test_helpers/session_test_helper"
require_relative "test_helpers/statement_upload_helper"

# The fixture users' password (test-only value, allowlisted for secret scanners in .gitleaks.toml)
FIXTURE_PASSWORD = "fixture-passphrase-42".freeze

module ActiveSupport
  class TestCase
    # Run tests in parallel with specified workers
    parallelize(workers: :number_of_processors)

    # Setup all fixtures in test/fixtures/*.yml for all tests in alphabetical order.
    fixtures :all

    # Rate limit counters live in the cache; start every test from zero
    setup { Rails.cache.clear }
  end
end
