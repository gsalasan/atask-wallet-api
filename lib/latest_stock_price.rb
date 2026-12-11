require_relative "latest_stock_price/version"
require_relative "latest_stock_price/errors"
require_relative "latest_stock_price/configuration"
require_relative "latest_stock_price/transport"
require_relative "latest_stock_price/client"
# Client for the "Latest Stock Price" API on RapidAPI.
#
# LatestStockPrice.configure { |c| c.api_key = ENV.fetch("RAPIDAPI_KEY") }
# LatestStockPrice.price(identifier: "RELIANCE")
# LatestStockPrice.prices(identifiers: %w[RELIANCE TCS])
# LatestStockPrice.price_all
module LatestStockPrice
  class << self
    attr_writer :configuration, :client

    def configuration
      @configuration ||= Configuration.new
    end

    def configure
      yield configuration
      @client = nil # rebuild with the new settings
      configuration
    end

    def client
      @client ||= Client.new(configuration)
    end

    # Forget the memoised client (tests swap in a fake one).
    def reset_client!
      @client = nil
    end

    def price(**options) = client.price(**options)
    def prices(**options) = client.prices(**options)
    def price_all = client.price_all
  end
end
