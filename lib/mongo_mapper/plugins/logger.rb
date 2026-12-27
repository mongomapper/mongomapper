# encoding: UTF-8
# frozen_string_literal: true

module MongoMapper
  module Plugins
    module Logger
      extend ActiveSupport::Concern

      module ClassMethods
        def logger
          MongoMapper.logger
        end
      end

      def logger
        self.class.logger
      end
    end
  end
end