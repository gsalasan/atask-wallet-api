# lib/latest_stock_price is gem-style, so it is required explicitly
# (it is excluded from autoloading in config/application.rb).
require "latest_stock_price"
LatestStockPrice.configure do |config|
# Set RAPIDAPI_KEY in your shell, or store it in `bin/rails credentials:edit` as:
# rapidapi:
# key: xxxxxxxx
config.api_key = ENV["RAPIDAPI_KEY"].presence || Rails.application.credentials.dig(:rapidapi, :key)
end
