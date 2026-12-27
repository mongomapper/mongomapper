# frozen_string_literal: true

module MongoMapper
  module Middleware
    # Usage:
    #
    #   config.middleware.insert_after \
    #     ActionDispatch::Callbacks,
    #     MongoMapper::Middleware::IdentityMap
    #
    # You have to insert after callbacks so the entire request is wrapped.
    class IdentityMap
      class Body
        extend Forwardable
        def_delegator :@target, :each

        def initialize(target, original)
          @target   = target
          @original = original
        end

        def close
          @target.close if @target.respond_to?(:close)
        ensure
          MongoMapper::Plugins::IdentityMap.enabled = @original
          MongoMapper::Plugins::IdentityMap.clear
        end
      end

      def initialize(app)
        @app = app
      end

      def call(env)
        MongoMapper::Plugins::IdentityMap.clear
        enabled = MongoMapper::Plugins::IdentityMap.enabled
        MongoMapper::Plugins::IdentityMap.enabled = true

        begin
          status, headers, body = @app.call(env)
        rescue Exception
          # No body is returned, so Body#close will never run. Clean up here or
          # the identity map stays enabled for later requests on this thread.
          MongoMapper::Plugins::IdentityMap.enabled = enabled
          MongoMapper::Plugins::IdentityMap.clear
          raise
        end

        [status, headers, Body.new(body, enabled)]
      end
    end
  end
end
