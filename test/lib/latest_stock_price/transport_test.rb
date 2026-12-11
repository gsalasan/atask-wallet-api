require "test_helper"
require "socket"

# Exercises the real Net::HTTP code against a throwaway local TCP server.
class LatestStockPrice::TransportTest < ActiveSupport::TestCase
  # Serves exactly one HTTP response, returns [request_line, headers] from #value.
  def serve_once(status_line: "200 OK", body: "[]")
    server = TCPServer.new("127.0.0.1", 0)

    thread = Thread.new do
      socket = server.accept
      request_line = socket.gets.to_s.chomp
      headers = {}

      while (line = socket.gets) && line != "\r\n"
        key, value = line.chomp.split(": ", 2)
        headers[key.downcase] = value
      end

      socket.write(
        "HTTP/1.1 #{status_line}\r\n" \
        "Content-Type: application/json\r\n" \
        "Content-Length: #{body.bytesize}\r\n" \
        "Connection: close\r\n\r\n#{body}"
      )
      socket.close

      [ request_line, headers ]
    ensure
      server.close
    end

    [ server.addr[1], thread ]
  end

  def client_for(port)
    config = LatestStockPrice::Configuration.new
    config.api_key = "local-key"
    config.base_url = "http://127.0.0.1:#{port}"
    config.open_timeout = 1
    config.read_timeout = 1

    LatestStockPrice::Client.new(config)
  end

  test "sends a real HTTP request with the right path, query and headers" do
    port, server = serve_once(body: [ { symbol: "RELIANCE", lastPrice: 1.5 } ].to_json)
    result = client_for(port).price(identifier: "RELIANCE", indices: "NIFTY 50")
    request_line, headers = server.value

    assert_equal 1.5, result.first["lastPrice"]
    assert_equal "GET /price?Identifier=RELIANCE&Indices=NIFTY%2050 HTTP/1.1", request_line
    assert_equal "local-key", headers["x-rapidapi-key"]
    assert_equal "latest-stock-price.p.rapidapi.com", headers["x-rapidapi-host"]
    assert_equal "application/json", headers["accept"]
  end

  test "a 429 from the server becomes RateLimitError" do
    port, server = serve_once(
      status_line: "429 Too Many Requests",
      body: %({"message":"Too many requests"})
    )

    error = assert_raises(LatestStockPrice::RateLimitError) { client_for(port).price_all }
    server.join

    assert_equal 429, error.status
  end

  test "connection refused becomes ConnectionError" do
    port = TCPServer.open("127.0.0.1", 0) { |server| server.addr[1] }

    assert_raises(LatestStockPrice::ConnectionError) { client_for(port).price_all }
  end

  test "a server that never answers becomes ConnectionError (read timeout)" do
    server = TCPServer.new("127.0.0.1", 0)
    thread = Thread.new do
      server.accept.tap do |socket|
        sleep 2
        socket.close
      end
    end

    assert_raises(LatestStockPrice::ConnectionError) { client_for(server.addr[1]).price_all }
  ensure
    thread&.kill
    server&.close
  end
end
