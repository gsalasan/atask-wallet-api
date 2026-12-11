require "json"
require "uri"

module LatestStockPrice
  # Thin client for https://rapidapi.com/suneetk92/api/latest-stock-price
  #
  # client = LatestStockPrice::Client.new
  # client.price(identifier: "RELIANCE") # GET /price?Identifier=RELIANCE
  # client.prices(identifiers: %w[RELIANCE TCS], indices: "NIFTY 50")
  # client.price_all # GET /priceAll
  #
  # Every method returns the parsed JSON (an Array of Hashes).
  class Client
    def initialize(configuration = LatestStockPrice.configuration, transport: Transport.new)
      @configuration = configuration
      @transport = transport
    end

    # One stock and/or one index.
    def price(identifier: nil, indices: nil)
      identifier = identifier.to_s.strip
      indices = indices.to_s.strip

      raise InvalidRequestError, "provide identifier and/or indices" if identifier.empty? && indices.empty?

      get("price", "Identifier" => identifier, "Indices" => indices)
    end

    # Several stocks at once (sent as a comma separated Identifier list).
    def prices(identifiers:, indices: nil)
      list = Array(identifiers).flat_map { |identifier| identifier.to_s.split(",") }
                          .map(&:strip).reject(&:empty?).uniq

      raise InvalidRequestError, "identifiers can't be empty" if list.empty?

      get("prices", "Identifier" => list.join(","), "Indices" => indices.to_s.strip)
    end

    # Every stock the API knows.
    def price_all
      get("priceAll")
    end

    private

    def get(path, query = {})
      @configuration.validate!
      response = @transport.call(
        url: build_url(path, query),
        headers: headers,
        open_timeout: @configuration.open_timeout,
        read_timeout: @configuration.read_timeout
      )

      handle(response)
    end

    def build_url(path, query)
      query = query.reject { |_key, value| value.to_s.empty? }
      url = "#{@configuration.base_url.chomp('/')}/#{path}"
      return url if query.empty?

      # encode_uri_component gives %20 for spaces ("NIFTY%2050"), not "+".
      pairs = query.map do |key, value|
        "#{URI.encode_uri_component(key)}=#{URI.encode_uri_component(value.to_s)}"
      end

      "#{url}?#{pairs.join('&')}"
    end

    def headers
      {
        "X-RapidAPI-Key" => @configuration.api_key,
        "X-RapidAPI-Host" => @configuration.host,
        "Accept" => "application/json",
        "User-Agent" => @configuration.user_agent
      }
    end

    def handle(response)
      case response.status
      when 200..299
        parse(response)
      when 401, 403
        raise AuthenticationError.new(
          "RapidAPI rejected the API key (HTTP #{response.status})",
          status: response.status,
          body: response.body
        )
      when 404
        raise NotFoundError.new(
          "Endpoint or symbol not found (HTTP 404)",
          status: 404,
          body: response.body
        )
      when 429
        raise RateLimitError.new(
          "RapidAPI rate limit / quota exceeded (HTTP 429)",
          status: 429,
          body: response.body
        )
      when 500..599
        raise ServerError.new(
          "RapidAPI server error (HTTP #{response.status})",
          status: response.status,
          body: response.body
        )
      else
        raise ApiError.new(nil, status: response.status, body: response.body)
      end
    end

    def parse(response)
      JSON.parse(response.body)
    rescue JSON::ParserError
      raise ApiError.new(
        "RapidAPI returned a non-JSON body",
        status: response.status,
        body: response.body
      )
    end
  end
end
