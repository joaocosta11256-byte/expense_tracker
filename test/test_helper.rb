ENV["RAILS_ENV"] ||= "test"
require_relative "../config/environment"
require "rails/test_help"
require_relative "test_helpers/session_test_helper"
require_relative "test_helpers/statement_upload_helper"
require_relative "test_helpers/receipt_helper"
require_relative "test_helpers/budget_query_helper"

# The fixture users' password (test-only value, allowlisted for secret scanners in .gitleaks.toml)
FIXTURE_PASSWORD = "fixture-passphrase-42".freeze

MALFORMED_MONTHS = [ { a: "b" }, [ "2026-11" ], "nonsense", "99999-01", "0000-00", "2026-13", "2026-11\n" ].freeze

module ActiveSupport
  class TestCase
    # Run tests in parallel with specified workers
    parallelize(workers: :number_of_processors)

    # Loaded here: Rails drops the connections before the teardown hook, and loading Blob then fails
    storage = ActiveStorage::Blob.service

    # Every worker stores files in its own folder, emptied before each test and removed at the end
    parallelize_setup { |worker| storage.root += "-#{worker}" }
    parallelize_teardown { FileUtils.rm_rf(storage.root) }
    Minitest.after_run { FileUtils.rm_rf(storage.root) }
    setup { FileUtils.rm_rf(storage.root) }

    # Setup all fixtures in test/fixtures/*.yml for all tests in alphabetical order.
    fixtures :all

    # Rate limit counters live in the cache; start every test from zero
    setup { Rails.cache.clear }
  end
end
