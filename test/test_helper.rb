ENV["RAILS_ENV"] ||= "test"
require_relative "../config/environment"
require "rails/test_help"
require_relative "support/factories"

# Cheap PBKDF2 in tests; production uses PasswordHasher::DEFAULT_ITERATIONS.
PasswordHasher.iterations = 1_000

module ActiveSupport
  class TestCase
    parallelize(workers: :number_of_processors)
    include Factories
  end
end
