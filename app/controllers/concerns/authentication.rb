# Bearer-token authentication backed by the sessions table (no gems).
module Authentication
  extend ActiveSupport::Concern

  included do
    before_action :authenticate!
  end

  private

  attr_reader :current_session

  def current_user
    current_session&.user
  end

  def authenticate!
    token = request.authorization.to_s[/\ABearer (\S+)\z/, 1]
    @current_session = Session.find_by_token(token)
    return if @current_session

    response.headers["WWW-Authenticate"] = 'Bearer realm="wallet-api"'
    render_error :unauthorized, "unauthorized", "Missing, invalid or expired token"
  end
end
