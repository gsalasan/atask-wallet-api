module Api
  module V1
    # Authenticated proxy to the LatestStockPrice library (protects the RapidAPI quota).
    class StockPricesController < ApplicationController
      # Order matters: the last matching rescue_from wins, so specific errors come after ApiError.
      rescue_from(LatestStockPrice::ApiError) do |error|
        render_error :bad_gateway, "upstream_error", error.message
      end
      rescue_from(LatestStockPrice::AuthenticationError) do |error|
        render_error :bad_gateway, "upstream_auth_failed", error.message
      end
      rescue_from(LatestStockPrice::RateLimitError) do |error|
        render_error :too_many_requests, "upstream_rate_limited", error.message
      end
      rescue_from(LatestStockPrice::ConnectionError) do |error|
        render_error :gateway_timeout, "upstream_unreachable", error.message
      end
      rescue_from(LatestStockPrice::ConfigurationError) do |error|
        render_error :service_unavailable, "stock_prices_not_configured", error.message
      end
      rescue_from(LatestStockPrice::InvalidRequestError) do |error|
        render_error :bad_request, "invalid_request", error.message
      end

      # GET /api/v1/stock_prices/price?identifier=RELIANCE&indices=NIFTY 50
      def price
        render json: {
          data: client.price(
            identifier: params[:identifier],
            indices: params[:indices]
          )
        }
      end

      # GET /api/v1/stock_prices/prices?identifiers=RELIANCE,TCS&indices=NIFTY 50
      def prices
        render json: {
          data: client.prices(
            identifiers: params[:identifiers].to_s.split(","),
            indices: params[:indices]
          )
        }
      end

      # GET /api/v1/stock_prices/price_all
      def price_all
        render json: { data: client.price_all }
      end

      private

      def client
        LatestStockPrice.client
      end
    end
  end
end
