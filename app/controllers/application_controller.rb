class ApplicationController < ActionController::API
include ErrorRendering # first, so Authentication can use render_error
include Authentication
end
