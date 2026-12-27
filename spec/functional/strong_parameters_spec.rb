# frozen_string_literal: true

require 'spec_helper'

describe "Strong parameters" do
  context 'A document with strong parameters protection' do
    if ::ActiveModel.const_defined?(:ForbiddenAttributesProtection)
      require "action_controller/metal/strong_parameters"

      before do
        @doc_class = Doc do
          plugin MongoMapper::Plugins::StrongParameters

          key :name, String
          key :admin, Boolean, :default => false
        end

        @doc = @doc_class.create(:name => 'Steve Sloan')
      end

      it "deprecates the older protection without a deprecator on ActiveSupport < 7.1" do
        ActiveSupport.stub(:version).and_return(Gem::Version.new('7.0.8'))
        doc_class = Doc()
        doc_class.singleton_class.should_receive(:deprecate).with(:attr_protected, :attr_accessible)
        doc_class.plugin MongoMapper::Plugins::StrongParameters
      end

      let(:params) {
        {name: "Permitted", admin: true}
      }

      let(:strong_params) {
        ActionController::Parameters.new params
      }

      it "allows assignment of attribute hashes" do
        @doc.attributes = params
        @doc.name.should =="Permitted"
      end

      it "doesn't allow mass assignment of ActionController::Parameters" do
        lambda {
          @doc.attributes = strong_params
        }.should raise_error(ActiveModel::ForbiddenAttributesError)
      end

      it "does not allow mass assignment of non-permitted attributes" do
        @doc.attributes = strong_params.permit(:name)
        @doc.admin.should == false
      end

      it "allows mass assignment of permitted attributes" do
        @doc.attributes = strong_params.permit(:name)
        @doc.name.should == "Permitted"
      end

      [:update_attributes, :update_attributes!].each do |method|
        describe "##{method}" do
          it "saves permitted attributes" do
            @doc.send(method, strong_params.permit(:name)).should be_truthy
            @doc.reload
            @doc.name.should == "Permitted"
            @doc.admin.should == false
          end

          it "doesn't allow unpermitted ActionController::Parameters" do
            lambda {
              @doc.send(method, strong_params)
            }.should raise_error(ActiveModel::ForbiddenAttributesError)
            @doc.reload.name.should == 'Steve Sloan'
          end
        end
      end
    end
  end
end
