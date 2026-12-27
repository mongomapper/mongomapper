# frozen_string_literal: true

module MongoMapper
  module Utils
    def self.get_safe_options(options)
      return {} unless options and options.key? :safe
      safe = options[:safe]
      safe = {:w => 1} if safe == true
      safe = {:w => 0} if safe == false
      safe = {:w => safe} if safe.is_a? Integer
      safe
    end

    def self.filter_param(name, raw_value)
      if ActiveSupport.version >= Gem::Version.new("6.0")
        # Rebuild when filter_attributes was reassigned or mutated in place.
        if @filter.nil? || @filter_attributes_snapshot != MongoMapper.filter_attributes
          require "active_support/parameter_filter"
          snapshot = MongoMapper.filter_attributes.dup
          @filter = ActiveSupport::ParameterFilter.new(snapshot)
          @filter_attributes_snapshot = snapshot
        end
        @filter.filter_param(name, raw_value)
      else
        raw_value
      end
    end
  end
end
