module LatestStockPrice
  class Configuration
    DEFAULT_HOST = "latest-stock-price.p.rapidapi.com".freeze

    attr_accessor :api_key, :host, :open_timeout, :read_timeout, :user_agent
    attr_writer :base_url

    def initialize
      @api_key = ENV["RAPIDAPI_KEY"]
      @host = DEFAULT_HOST
      @base_url = nil
      @open_timeout = 5 # seconds
      @read_timeout = 10 # seconds
      @user_agent = "latest_stock_price-ruby/#{VERSION}"
    end

    # Overridable (tests point it at a local server); defaults to https://<host>.
    def base_url
      @base_url || "https://#{host}"
    end

    def validate!
      return if api_key.to_s.strip != ""

      raise ConfigurationError,
            "RapidAPI key is missing: set ENV['RAPIDAPI_KEY'] or LatestStockPrice.configure { |c| c.api_key = ... }"
    end
  end
end
