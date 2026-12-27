# encoding: UTF-8
# frozen_string_literal: true

module MongoMapper
  module Translation
    include ActiveModel::Translation

    def i18n_scope
      :mongo_mapper
    end
  end
end