require 'capybara/rspec'

Capybara.default_max_wait_time = 5

# Configure Selenium for system tests
Capybara.register_driver :selenium_chrome_headless do |app|
  options = Selenium::WebDriver::Chrome::Options.new
  options.add_argument('--headless=new')
  options.add_argument('--no-sandbox')
  options.add_argument('--disable-dev-shm-usage')
  options.add_argument('--disable-gpu')
  options.add_argument('--window-size=1920,1080')

  Capybara::Selenium::Driver.new(app, browser: :chrome, options: options)
end

# Mobile viewport driver
Capybara.register_driver :selenium_chrome_headless_mobile do |app|
  options = Selenium::WebDriver::Chrome::Options.new
  options.add_argument('--headless=new')
  options.add_argument('--no-sandbox')
  options.add_argument('--disable-dev-shm-usage')
  options.add_argument('--disable-gpu')
  options.add_argument('--window-size=375,812')

  Capybara::Selenium::Driver.new(app, browser: :chrome, options: options)
end

# Capybara 3.40 vide le stockage du navigateur entre deux exemples avec l'origine
# « * », que Chrome 158 refuse (« * is not a valid URL »). On vise donc l'origine
# du serveur de test. À retirer quand Capybara aura publié un correctif.
module ChromeStorageOriginFix
  private

  def execute_cdp(cmd, params = {})
    if cmd == 'Storage.clearDataForOrigin' && params[:origin] == '*'
      server = session&.server
      return unless server

      params = params.merge(origin: server.base_url)
    end

    super(cmd, params)
  end
end

require 'capybara/selenium/driver'
Capybara::Selenium::Driver::ChromeDriver.prepend(ChromeStorageOriginFix)

Capybara.javascript_driver = :selenium_chrome_headless

RSpec.configure do |config|
  config.before(:each, type: :system) do
    driven_by :selenium_chrome_headless
  end

  config.before(:each, type: :system, mobile: true) do
    driven_by :selenium_chrome_headless_mobile
  end
end
