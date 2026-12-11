module Api
  module V1
    class SessionsController < ApplicationController
      skip_before_action :authenticate!, only: :create

      # POST /api/v1/session
      def create
        user = User.authenticate(
          email: params[:email].to_s,
          password: params[:password].to_s
        )

        unless user
          return render_error(
            :unauthorized,
            "invalid_credentials",
            "Invalid email or password"
          )
        end

        session, token = Session.start!(
          user,
          ip_address: request.remote_ip,
          user_agent: request.user_agent
        )

        render json: {
          token: token,
          token_type: "Bearer",
          expires_at: session.expires_at.iso8601,
          user: { id: user.id, name: user.name, email: user.email }
        }, status: :created
      end

      # DELETE /api/v1/session
      def destroy
        current_session.destroy!
        head :no_content
      end
    end
  end
end
