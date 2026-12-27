# encoding: UTF-8
# frozen_string_literal: true

module MongoMapper
  module Plugins
    module GlobalID
      extend ActiveSupport::Concern
      include ::GlobalID::Identification
    end
  end
end
