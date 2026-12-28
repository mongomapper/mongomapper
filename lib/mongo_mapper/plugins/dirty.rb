# encoding: UTF-8
# frozen_string_literal: true

module MongoMapper
  module Plugins
    module Dirty
      extend ActiveSupport::Concern
      include ::ActiveModel::Dirty

      module ClassMethods
        def create_accessors_for(key)
          super.tap do
            define_attribute_methods([key.name])
          end
        end
      end

      def save_to_collection(*)
        super.tap do
          changes_applied
        end
      end

      def reload!
        super.tap do
          clear_changes_information
        end
      end

    private

      # ActiveModel implements this as `attributes.include?(attr_name)`, which
      # serializes the whole document. It runs on every respond_to? miss, and so
      # on every blank? / present? call (via respond_to?(:empty?)). Give the same
      # answer by looking at only the key or embedded association in question.
      def attribute_method?(attr_name)
        name = attr_name.to_s
        key = self.class.unaliased_keys[name]
        return true if key && (key.type == ObjectId || !read_key(name).nil?)

        embedded_associations.any? do |association|
          association.name.to_s == name && instance_variable_get(association.ivar)
        end
      end

      def write_key(key_name, value)
        key_name = unalias_key(key_name)

        if !keys.key?(key_name)
          super
        else
          # find the MongoMapper::Plugins::Keys::Key
          _, key = keys.detect { |n, v| n == key_name }

          # typecast to the new value
          old_value = read_key(key_name)
          new_value = key.get(key.set(value))

          # only mark changed if really changed value (after typecasting)
          unless unchanged_value?(key, old_value, new_value)
            attribute_will_change!(key_name)
          end

          super
        end
      end

      def unchanged_value?(key, old_value, new_value)
        return false unless old_value == new_value
        return true unless compared_by_id?(old_value)

        key.set(old_value) == key.set(new_value)
      end

      # Embedded documents are equal when their ids match, whatever they contain,
      # unless the class defines its own equality.
      def compared_by_id?(value)
        case value
        when ::Array, ::Set
          value.any? { |element| compared_by_id?(element) }
        when ::MongoMapper::EmbeddedDocument
          value.method(:==).owner == Equality
        else
          false
        end
      end
    end
  end
end
