# frozen_string_literal: true

require "test_helper"
require "open3"

class BenchmarkRolesForScriptTest < Minitest::Test
  SCRIPT = File.expand_path("dummy/script/benchmark_roles_for.rb", __dir__)

  def test_refuses_to_run_outside_development_or_test
    output, status = run_script(<<~RUBY)
      def inquiry.development? = false
      def inquiry.test? = false
    RUBY

    refute_predicate status, :success?
    assert_includes output, "runs only in development or test"
    refute_includes output, "role_for queries"
  end

  def test_development_passes_the_environment_guard
    output, = run_script(<<~RUBY)
      def inquiry.development? = true
      def inquiry.test? = false
    RUBY

    refute_includes output, "runs only in development or test"
  end

  private

  def run_script(inquiry_methods)
    Open3.capture2e(
      RbConfig.ruby,
      "-e",
      <<~RUBY
        module Rails
          def self.env
            inquiry = Object.new
            inquiry.instance_eval do
              #{inquiry_methods}
            end
            inquiry
          end
        end
        load #{SCRIPT.inspect}
      RUBY
    )
  end
end
