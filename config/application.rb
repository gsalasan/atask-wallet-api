require_relative "boot"
require "rails"

# Only the frameworks this API needs (same set `rails new --minimal` generated).
require "active_model/railtie"
require "active_record/railtie"
require "action_controller/railtie"
require "action_view/railtie"
require "rails/test_unit/railtie"

# Require the gems listed in Gemfile, including any gems
# you've limited to :test, :development, or :production.
Bundler.require(*Rails.groups)

module WalletApi
  class Application < Rails::Application
    # Initialize configuration defaults for originally generated Rails version.
    config.load_defaults 8.1

    # lib/ is autoloaded, EXCEPT the gem-style LatestStockPrice library:
    # it is a self-contained gem layout (VERSION constant, its own requires),
    # so it is required explicitly from config/initializers/latest_stock_price.rb.
    config.autoload_lib(ignore: %w[assets tasks latest_stock_price latest_stock_price.rb])

    # Only loads a smaller set of middleware suitable for API only apps.
    config.api_only = true
  end
end
