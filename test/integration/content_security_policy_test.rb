require "test_helper"

class ContentSecurityPolicyTest < ActionDispatch::IntegrationTest
  test "pages send a strict script policy with a nonce" do
    get new_session_path
    policy = response.headers["Content-Security-Policy"]

    script_src = policy[/script-src [^;]*/]
    assert_match "'self'", script_src
    assert_match(/'nonce-[^']{16,}'/, script_src)
    assert_no_match "unsafe-inline", script_src
    assert_no_match "unsafe-eval", script_src
    assert_match "object-src 'none'", policy
    assert_match "frame-ancestors 'none'", policy
  end

  test "importmap scripts carry the nonce and no third-party script host is used" do
    get new_session_path
    nonce = response.headers["Content-Security-Policy"][/'nonce-([^']+)'/, 1]

    assert_select "script[type=importmap][nonce=?]", nonce
    assert_no_match "ga.jspm.io", response.body
  end

  test "the nonce stays the same across requests in a session" do
    get new_session_path
    first = response.headers["Content-Security-Policy"][/'nonce-([^']+)'/, 1]
    get new_registration_path
    assert_equal first, response.headers["Content-Security-Policy"][/'nonce-([^']+)'/, 1]
  end
end
