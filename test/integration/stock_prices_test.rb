require "test_helper"

class StockPricesTest < ActionDispatch::IntegrationTest
  # Duck-typed stand-in for LatestStockPrice::Client.
  class FakeClient
    attr_reader :calls

    def initialize(error: nil)
      @error = error
      @calls = []
    end

    def price(**args) = record(:price, args)
    def prices(**args) = record(:prices, args)
    def price_all = record(:price_all, {})

    private

    def record(name, args)
      @calls << [ name, args ]
      raise @error if @error

      [ { "symbol" => "RELIANCE", "lastPrice" => 2900.5 } ]
    end
  end

  setup do
    @headers = auth_headers(create_user)
    @fake = FakeClient.new
    LatestStockPrice.client = @fake
  end

  teardown { LatestStockPrice.reset_client! }

  test "requires authentication" do
    get "/api/v1/stock_prices/price_all"

    assert_response :unauthorized
    assert_empty @fake.calls
  end

  test "price proxies identifier and indices" do
    get "/api/v1/stock_prices/price",
        params: { identifier: "RELIANCE", indices: "NIFTY 50" },
        headers: @headers

    assert_response :success
    assert_equal 2900.5, response.parsed_body.dig("data", 0, "lastPrice")
    assert_equal [ [ :price, { identifier: "RELIANCE", indices: "NIFTY 50" } ] ], @fake.calls
  end

  test "prices splits a comma separated list" do
    get "/api/v1/stock_prices/prices",
        params: { identifiers: "RELIANCE,TCS" },
        headers: @headers

    assert_response :success
    assert_equal [ [ :prices, { identifiers: %w[RELIANCE TCS], indices: nil } ] ], @fake.calls
  end

  test "price_all proxies" do
    get "/api/v1/stock_prices/price_all", headers: @headers

    assert_response :success
    assert_equal [ [ :price_all, {} ] ], @fake.calls
  end

  test "library errors are mapped to HTTP statuses" do
    {
      LatestStockPrice::InvalidRequestError.new("bad") => [ :bad_request, "invalid_request" ],
      LatestStockPrice::ConfigurationError.new("no key") => [ :service_unavailable, "stock_prices_not_configured" ],
      LatestStockPrice::RateLimitError.new(nil, status: 429) => [ :too_many_requests, "upstream_rate_limited" ],
      LatestStockPrice::AuthenticationError.new(nil, status: 403) => [ :bad_gateway, "upstream_auth_failed" ],
      LatestStockPrice::ServerError.new(nil, status: 500) => [ :bad_gateway, "upstream_error" ],
      LatestStockPrice::ConnectionError.new("timeout") => [ :gateway_timeout, "upstream_unreachable" ]
    }.each do |error, (status, code)|
      LatestStockPrice.client = FakeClient.new(error: error)

      get "/api/v1/stock_prices/price_all", headers: @headers

      assert_response status, "#{error.class} should be #{status}"
      assert_equal code, response.parsed_body.dig("error", "code")
    end
  end

  test "without an API key configured the real client answers 503, not 500" do
    LatestStockPrice.reset_client!
    config = LatestStockPrice::Configuration.new
    config.api_key = nil
    LatestStockPrice.client = LatestStockPrice::Client.new(config)

    get "/api/v1/stock_prices/price_all", headers: @headers

    assert_response :service_unavailable
  end
end
