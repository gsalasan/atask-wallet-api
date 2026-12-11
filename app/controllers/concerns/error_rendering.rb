# One JSON error shape for the whole API.
module ErrorRendering
  extend ActiveSupport::Concern

  included do
    rescue_from ActiveRecord::RecordNotFound do
      render_error :not_found, "not_found", "Resource not found"
    end

    rescue_from ActiveRecord::RecordInvalid do |error|
      render_error(
        :unprocessable_content,
        "validation_failed",
        error.record.errors.full_messages.to_sentence,
        details: error.record.errors.to_hash
      )
    end

    rescue_from ActionController::ParameterMissing do |error|
      render_error :bad_request, "parameter_missing", error.message
    end
  end

  private

  def render_error(status, code, message, details: nil)
    render json: {
      error: { code: code, message: message, details: details }.compact
    }, status: status
  end
end
