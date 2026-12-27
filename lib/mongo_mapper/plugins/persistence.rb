# encoding: UTF-8
# frozen_string_literal: true

module MongoMapper
  module Plugins
    module Persistence
      extend ActiveSupport::Concern

      module ClassMethods
        def inherited(subclass)
          unless subclass.embeddable?
            subclass.connection(connection)
            subclass.set_database_name(database_name)
            subclass.set_collection_name(collection_name) unless subclass.explicit_collection_defined?
          end
          super
        end

        def connection(mongo_connection=nil)
          assert_supported
          if mongo_connection.nil? && MongoMapper.connection?
            @connection ||= MongoMapper.connection
          else
            @connection = mongo_connection
          end
          @connection
        end

        def set_database_name(name)
          assert_supported
          @database_name = name
        end

        def database_name
          assert_supported
          @database_name ||= nil   # ||= idiom prevents uninitialized ivar warnings.
        end

        def database
          assert_supported
          if database_name.nil?
            MongoMapper.database
          else
            connection.use(database_name).database
          end
        end

        def set_collection_name(name)
          assert_supported
          @collection_name = name
        end

        def collection_name
          assert_supported
          @collection_name ||= self.to_s.tableize.gsub(/\//, '.')
        end

        def collection
          assert_supported
          database.collection(collection_name, collection_options)
        end

        def collection_options
          {}
        end

      private

        def assert_supported
          @embeddable ||= embeddable?
          if @embeddable
            raise MongoMapper::NotSupported.new('This is not supported for embeddable documents at this time.')
          end
        end
      end

      def collection
        _root_document.class.collection
      end

      def database
        _root_document.class.database
      end
    end
  end
end
