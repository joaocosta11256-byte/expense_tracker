require "capybara"
require "capybara/selenium/driver"
require "capybara/selenium/driver_specializations/chrome_driver"

# Workarounds for Capybara 3.40 on Chrome 158+. Each one has its own condition for being removed.

# Capybara clears browser data between tests with Storage.clearDataForOrigin("*"), which Chrome 158+
# rejects (teamcapybara/capybara#2865). Fall back to clearing cookies, which is all this app keeps
# (it doesn't use localStorage). Remove once a Capybara release includes teamcapybara/capybara#2868.
module ChromeResetOriginWorkaround
  def reset!
    super
  rescue Selenium::WebDriver::Error::InvalidArgumentError => error
    raise unless error.message.include?("is not a valid URL")

    execute_cdp("Network.clearBrowserCookies")
  end
end
Capybara::Selenium::Driver::ChromeDriver.prepend(ChromeResetOriginWorkaround)

# Chrome 158 reports any command on a node that a full page load just replaced (text, visibility,
# attributes...) as an UnknownError instead of a stale element, so Capybara gives up instead of
# retrying the query against the new page. Every element command goes through Bridge#execute.
# teamcapybara/capybara#2864 proposes a fix for text and visibility only, so check what a release
# covers before removing this.
module ChromeDetachedNodeWorkaround
  private
    def execute(...)
      super
    rescue Selenium::WebDriver::Error::UnknownError => error
      raise unless error.message.include?("does not belong to the document")

      raise Selenium::WebDriver::Error::StaleElementReferenceError, error.message
    end
end
Selenium::WebDriver::Remote::Bridge.prepend(ChromeDetachedNodeWorkaround)
