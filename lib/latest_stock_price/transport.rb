require "net/http"
require "openssl"
require "uri"

module LatestStockPrice
  # The only place that talks to the network (Net::HTTP, stdlib).
  # Anything responding to #call(url:, headers:, open_timeout:, read_timeout:)
  # and returning a Response can replace it, which is how tests avoid real HTTP.
  class Transport
    Response = Struct.new(:status, :body, keyword_init: true)

    NETWORK_ERRORS = [
      Net::OpenTimeout,
      Net::ReadTimeout,
      SocketError,
      EOFError,
      IOError,
      SystemCallError,
      OpenSSL::SSL::SSLError
    ].freeze

    def call(url:, headers:, open_timeout:, read_timeout:) 
      uri = URI.parse(url)
      request = Net::HTTP::Get.new(uri, headers)
      response = Net::HTTP.start(
        uri.host,
        uri.port,
        use_ssl: uri.scheme == "https",
        open_timeout: open_timeout,
        read_timeout: read_timeout
      ) { |http| http.request(request) }

      Response.new(status: response.code.to_i, body: response.body.to_s)
    rescue *NETWORK_ERRORS => error
      raise ConnectionError, "#{error.class}: #{error.message}"
    end
  end
end
