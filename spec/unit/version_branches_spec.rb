# frozen_string_literal: true

require 'spec_helper'
require 'mongo_mapper/railtie'

# Branches for other versions of our dependencies, which are picked when the file
# is loaded. See spec/support/forked_process.rb for why these need a fork.
if ForkedProcess.supported?
  describe "Branches for other versions, picked at load time" do
    include ForkedProcess

    context "with ActiveSupport < 7.0" do
      it "should remove the validations of a removed key using Callback#raw_filter" do
        in_forked_process('ActiveSupport < 7.0') do
          callback_class = ActiveSupport::Callbacks::Callback
          unless callback_class.method_defined?(:raw_filter)
            callback_class.send(:alias_method, :raw_filter, :filter)
          end
          # Rails 5 doesn't allow an included block to be evaluated twice.
          MongoMapper::Plugins::Keys.send(:remove_instance_variable, :@_included_block)
          stub_const('ActiveSupport::VERSION::MAJOR', 6)
          reload_lib_file('mongo_mapper/plugins/keys.rb')

          klass = EDoc do
            key :title, String, :required => true
            key :age, Integer, :required => true
          end
          callback = klass._validate_callbacks.first
          callback.stub(:raw_filter).and_return(:the_raw_filter)
          klass.send(:callback_filter, callback).should == :the_raw_filter
          callback.unstub(:raw_filter)

          klass.remove_key :title
          doc = klass.new
          doc.valid?.should be(false)
          doc.errors[:title].should be_empty
          doc.errors[:age].should_not be_empty
        end
      end
    end

    context "with ActiveModel <= 4.0" do
      [[3, 2], [4, 0]].each do |major, minor|
        it "should set the class of the uniqueness validator with #setup on #{major}.#{minor}" do
          in_forked_process("ActiveModel #{major}.#{minor}") do
            stub_const('ActiveModel::VERSION::MAJOR', major)
            stub_const('ActiveModel::VERSION::MINOR', minor)
            reload_lib_file('mongo_mapper/plugins/validations.rb')

            klass = double('model class', :exists? => true)
            validator = MongoMapper::Plugins::Validations::UniquenessValidator.new(:attributes => [:name])
            validator.setup(klass)

            record = EDoc { key :name, String }.new(:name => 'John')
            validator.validate_each(record, :name, 'John')
            record.errors[:name].should_not be_empty
          end
        end
      end
    end

    context "with Rails < 3.2" do
      it "should map exceptions to response statuses in ActionDispatch::ShowExceptions" do
        in_forked_process('Rails < 3.2') do
          responses = {}
          ActionDispatch::ShowExceptions.define_singleton_method(:rescue_responses) { responses }
          Rails.stub(:version).and_return('3.1.0')
          reload_lib_file('mongo_mapper/railtie.rb')

          responses.should == {
            'MongoMapper::DocumentNotFound' => :not_found,
            'MongoMapper::InvalidKey'       => :unprocessable_entity,
            'MongoMapper::InvalidScheme'    => :unprocessable_entity,
            'MongoMapper::NotSupported'     => :unprocessable_entity
          }
        end
      end
    end
  end

  describe ForkedProcess do
    include ForkedProcess

    it "should fail the example when the block fails" do
      lambda {
        in_forked_process('failure') { 1.should == 2 }
      }.should raise_error(RuntimeError, /Failed in the forked process: .*expected: 2/m)
    end

    it "should not change the parent process" do
      value = 1
      in_forked_process('isolation') { value = 2 }
      value.should == 1
    end
  end
end
