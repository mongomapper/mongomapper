# frozen_string_literal: true

require 'active_support/json'

module MongoMapper
  # ActiveSupport < 7.2.4 and 8.0.x pass `quirks_mode: true` to the json gem.
  # json >= 3 (bundled with Ruby 4) raises ArgumentError for that option, which
  # breaks every #to_json and ActiveSupport::JSON.decode call.
  #
  # json has accepted scalar roots by default since 2.0, so the option can simply
  # be dropped. Each patch is applied only if ActiveSupport is actually broken.
  module JSONQuirksMode # :nodoc:
    module Encoder
      private

      def stringify(jsonified)
        ::JSON.generate(jsonified, max_nesting: false)
      end
    end

    module Decoder
      def decode(json)
        data = ::JSON.parse(json)
        ActiveSupport.parse_json_times ? convert_dates_from(data) : data
      end

      # ActiveSupport >= 7.1 aliases load to its own decode, bypassing ours.
      if ActiveSupport::JSON.respond_to?(:load)
        def load(json)
          decode(json)
        end
      end
    end

    def self.rejected?
      yield
      false
    rescue ArgumentError => e
      raise unless e.message.include?('quirks_mode')
      true
    end

    def self.apply
      encoder = ActiveSupport::JSON::Encoding::JSONGemEncoder

      encoder.prepend(Encoder) if rejected? { encoder.new.encode(nil) }
      ActiveSupport::JSON.singleton_class.prepend(Decoder) if rejected? { ActiveSupport::JSON.decode('null') }
    end
  end
end

MongoMapper::JSONQuirksMode.apply
