# encoding: UTF-8
# frozen_string_literal: true

require 'bigdecimal'
require 'bigdecimal/util'

module MongoMapper
  module Extensions
    # Stored in MongoDB as Decimal128, which holds up to 34 significant digits.
    module BigDecimal
      PRECISION = BSON::Decimal128::MAX_DIGITS_OF_PRECISION

      def to_mongo(value)
        return if value.blank?

        decimal =
          case value
          when ::BigDecimal      then value
          when ::String          then value.to_d
          when ::Rational        then BigDecimal(value, PRECISION)
          when BSON::Decimal128  then value.to_big_decimal
          else BigDecimal(value.to_s)
          end

        # The driver refuses to save more digits than Decimal128 can hold, so
        # round here. The document then has the same value before and after a
        # reload.
        decimal.finite? ? decimal.mult(1, PRECISION) : decimal
      end

      # bson < 5 returns a BSON::Decimal128 instead of a BigDecimal, and existing
      # data may hold other types, such as floats or strings.
      def from_mongo(value)
        to_mongo(value)
      end
    end
  end
end

class BigDecimal
  extend MongoMapper::Extensions::BigDecimal
end
