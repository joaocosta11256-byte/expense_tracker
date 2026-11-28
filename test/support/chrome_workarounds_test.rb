require "test_helper"
require_relative "chrome_workarounds"

class ChromeWorkaroundsTest < ActiveSupport::TestCase
  DETACHED_NODE_MESSAGE =
    'unknown error: unhandled inspector error: {"code":-32000,"message":"Node with given id does not belong to the document"}'

  FakeHttp = Struct.new(:error) do
    def call(*) = raise(error)
  end

  test "any read of a node Chrome 158 reports as detached is raised as stale, so Capybara retries" do
    element = element_raising Selenium::WebDriver::Error::UnknownError.new(DETACHED_NODE_MESSAGE)

    [ -> { element.text }, -> { element.displayed? }, -> { element.attribute("class") } ].each do |read|
      error = assert_raises(Selenium::WebDriver::Error::StaleElementReferenceError) { read.call }
      assert_includes error.message, DETACHED_NODE_MESSAGE
    end
  end

  test "other unknown errors are not hidden" do
    element = element_raising Selenium::WebDriver::Error::UnknownError.new("unknown error: something else")
    assert_raises(Selenium::WebDriver::Error::UnknownError) { element.text }
  end

  private
    def element_raising(error)
      bridge = Selenium::WebDriver::Remote::Bridge.new(http_client: FakeHttp.new(error))
      bridge.instance_variable_set(:@session_id, "session-1")
      Selenium::WebDriver::Element.new(bridge, "node-1")
    end
end
