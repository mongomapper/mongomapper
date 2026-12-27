# encoding: UTF-8
# frozen_string_literal: true

module MongoMapper
  module Extensions
    module Integer
      def to_mongo(value)
        value_to_i = value.to_i
        if value_to_i == 0 && value != value_to_i
          value.to_s =~ /^(0x|0b)?0+/ ? 0 : nil
        else
          value_to_i
        end
      end

      def from_mongo(value)
        value && value.to_i
      end
    end
  end
end

class Integer
  extend MongoMapper::Extensions::Integer
end
