# encoding: UTF-8
module MongoMapper
  module Plugins
    module GlobalID
      extend ActiveSupport::Concern
      include ::GlobalID::Identification
    end
  end
end
