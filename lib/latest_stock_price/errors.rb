module LatestStockPrice
  class Error < StandardError; end

  # Raised before any HTTP call.
  class ConfigurationError < Error; end
  class InvalidRequestError < Error; end

  # Network level: timeouts, DNS, connection refused, TLS.
  class ConnectionError < Error; end

  # The API answered, but not with success.
  class ApiError < Error
    attr_reader :status, :body

    def initialize(message = nil, status: nil, body: nil)
      @status = status
      @body = body
      super(message || "RapidAPI responded with HTTP #{status}")
    end
  end

  class AuthenticationError < ApiError; end # 401 / 403: bad key or not subscribed
  class NotFoundError < ApiError; end # 404
  class RateLimitError < ApiError; end # 429: quota exceeded
  class ServerError < ApiError; end # 5xx
end
