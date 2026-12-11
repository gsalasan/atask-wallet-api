require "test_helper"

class LatestStockPrice::ClientTest < ActiveSupport::TestCase
  Response = LatestStockPrice::Transport::Response

  # Records the request and replays a canned response. No network involved.
  class FakeTransport
    attr_reader :calls

    def initialize(status: 200, body: "[]", error: nil)
      @status = status
      @body = body
      @error = error
      @calls = []
    end

    def call(**request)
      @calls << request
      raise @error if @error

      Response.new(status: @status, body: @body)
    end
  end

  def client_with(transport, api_key: "test-key")
    config = LatestStockPrice::Configuration.new
    config.api_key = api_key
    LatestStockPrice::Client.new(config, transport: transport)
  end

  SAMPLE = [ { "symbol" => "RELIANCE", "identifier" => "RELIANCE", "lastPrice" => 2900.5 } ].to_json

  test "price calls /price with Identifier and RapidAPI headers" do
    transport = FakeTransport.new(body: SAMPLE)
    result = client_with(transport).price(identifier: "RELIANCE")

    assert_equal "RELIANCE", result.first["symbol"]

    call = transport.calls.sole
    assert_equal "https://latest-stock-price.p.rapidapi.com/price?Identifier=RELIANCE", call[:url]
    assert_equal "test-key", call[:headers]["X-RapidAPI-Key"]
    assert_equal "latest-stock-price.p.rapidapi.com", call[:headers]["X-RapidAPI-Host"]
  end

  test "price encodes spaces as %20 and sends both params" do
    transport = FakeTransport.new
    client_with(transport).price(identifier: "TCS", indices: "NIFTY 50")

    assert_equal "https://latest-stock-price.p.rapidapi.com/price?Identifier=TCS&Indices=NIFTY%2050",
                 transport.calls.sole[:url]
  end

  test "price needs identifier or indices" do
    assert_raises(LatestStockPrice::InvalidRequestError) { client_with(FakeTransport.new).price }
    assert_raises(LatestStockPrice::InvalidRequestError) do
      client_with(FakeTransport.new).price(identifier: " ")
    end
  end

  test "prices joins identifiers with commas, cleaning blanks and duplicates" do
    transport = FakeTransport.new
    client_with(transport).prices(identifiers: [ "RELIANCE", " TCS,INFY ", "", "TCS" ])

    assert_equal "https://latest-stock-price.p.rapidapi.com/prices?Identifier=RELIANCE%2CTCS%2CINFY",
                 transport.calls.sole[:url]
  end

  test "prices rejects an empty list" do
    assert_raises(LatestStockPrice::InvalidRequestError) do
      client_with(FakeTransport.new).prices(identifiers: [])
    end
    assert_raises(LatestStockPrice::InvalidRequestError) do
      client_with(FakeTransport.new).prices(identifiers: nil)
    end
  end

  test "price_all calls /priceAll without a query" do
    transport = FakeTransport.new(body: SAMPLE)
    client_with(transport).price_all

    assert_equal "https://latest-stock-price.p.rapidapi.com/priceAll", transport.calls.sole[:url]
  end

  test "missing api key fails before any HTTP request" do
    transport = FakeTransport.new

    assert_raises(LatestStockPrice::ConfigurationError) do
      client_with(transport, api_key: nil).price_all
    end

    assert_empty transport.calls
  end

  test "HTTP errors map to specific exceptions that keep status and body" do
    {
      401 => LatestStockPrice::AuthenticationError,
      403 => LatestStockPrice::AuthenticationError,
      404 => LatestStockPrice::NotFoundError,
      429 => LatestStockPrice::RateLimitError,
      503 => LatestStockPrice::ServerError,
      418 => LatestStockPrice::ApiError
    }.each do |status, error_class|
      error = assert_raises(error_class) do
        client_with(FakeTransport.new(status: status, body: "nope")).price_all
      end

      assert_equal status, error.status
      assert_equal "nope", error.body
      assert_kind_of LatestStockPrice::Error, error
    end
  end

  test "a non-JSON success body raises ApiError" do
    assert_raises(LatestStockPrice::ApiError) do
      client_with(FakeTransport.new(body: "<html>")).price_all
    end
  end

  test "network failures surface as ConnectionError" do
    transport = FakeTransport.new(error: LatestStockPrice::ConnectionError.new("timeout"))

    assert_raises(LatestStockPrice::ConnectionError) { client_with(transport).price_all }
  end
end
