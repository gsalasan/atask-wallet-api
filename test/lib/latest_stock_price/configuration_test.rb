require "test_helper"

class LatestStockPrice::ConfigurationTest < ActiveSupport::TestCase
  test "has sensible defaults" do
    config = LatestStockPrice::Configuration.new

    assert_equal "latest-stock-price.p.rapidapi.com", config.host
    assert_equal "https://latest-stock-price.p.rapidapi.com", config.base_url
    assert_equal 5, config.open_timeout
    assert_equal 10, config.read_timeout
  end

  test "validate! requires an api key" do
    config = LatestStockPrice::Configuration.new
    config.api_key = " "

    assert_raises(LatestStockPrice::ConfigurationError) { config.validate! }

    config.api_key = "abc"
    assert_nil config.validate!
  end

  test "base_url can be overridden" do
    config = LatestStockPrice::Configuration.new
    config.base_url = "http://127.0.0.1:9999"

    assert_equal "http://127.0.0.1:9999", config.base_url
  end

  test "module level configure rebuilds the client" do
    old_key = LatestStockPrice.configuration.api_key
    first = LatestStockPrice.client

    LatestStockPrice.configure { |config| config.api_key = "changed" }

    assert_not_same first, LatestStockPrice.client
  ensure
    LatestStockPrice.configure { |config| config.api_key = old_key }
  end
end
