ENV["RAILS_ENV"] ||= "test"
require_relative "../config/environment"
require "rails/test_help"
require "mocha/minitest"

Dir[File.join(File.dirname(__FILE__), "./support/**/*.rb")].each { |f| require(f) }

# Mailers pick their delivery method from Rails.env as they load, so they are loaded before a test can stub it.
Rails.autoloaders.main.eager_load_dir(Rails.root.join("app/mailers"))

module ActiveSupport
  class TestCase
    # Run tests in parallel with specified workers
    parallelize(workers: :number_of_processors)

    # Setup all fixtures in test/fixtures/*.yml for all tests in alphabetical order.
    fixtures :all

    # Ensure consistent locale for all tests
    setup do
      I18n.locale = :en
    end



    # Removes new lines and whitespace between HTML tags for comparison
    def flattened_html(html)
      html.gsub(/\s+/, " ").strip
    end

    def signed_rendered_at(time = 6.seconds.ago)
      Rails.application.message_verifier(:spam_prevention).generate(time.to_i)
    end

    def with_env(variables)
      original = ENV.to_h.slice(*variables.keys)
      ENV.update(variables)
      yield
    ensure
      variables.each_key { |name| ENV[name] = original[name] }
    end

    def with_turnstile_enabled(&block)
      with_env("TURNSTILE_ENABLED" => "true", &block)
    end
  end
end
