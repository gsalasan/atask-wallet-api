require_relative "lib/latest_stock_price/version"

Gem::Specification.new do |spec|
  spec.name = "latest_stock_price"
  spec.version = LatestStockPrice::VERSION
  spec.authors = [ "Gean Mukti Salasan" ]
  spec.summary = "Tiny Net::HTTP client for the Latest Stock Price API on RapidAPI"
  spec.description = "Wraps the price, prices and priceAll endpoints. No runtime dependencies."
  spec.homepage = "https://rapidapi.com/suneetk92/api/latest-stock-price"
  spec.license = "MIT"
  spec.required_ruby_version = ">= 3.2"
  spec.files = Dir["lib/latest_stock_price.rb", "lib/latest_stock_price/**/*.rb"]
  spec.require_paths = [ "lib" ]
end
