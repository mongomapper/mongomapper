# frozen_string_literal: true

require 'spec_helper'

module Serialization
  class List
    include MongoMapper::Document
    key :name
    many :items,          :class_name => 'Serialization::Item'
    belongs_to :creator,  :class_name => 'Serialization::User'
  end

  class Assignment
    include MongoMapper::EmbeddedDocument
    belongs_to :assigned_by,  :class_name => 'Serialization::User'
    belongs_to :user,         :class_name => 'Serialization::User'

    def serializable_hash(options = {})
      super({:only => :user_id}.merge(options))
    end
  end

  class Item
    include MongoMapper::Document

    key :title
    key :description
    many :assignments, :class_name => 'Serialization::Assignment'

    def a_method
      1
    end
  end


  class User
    include MongoMapper::Document
    key :name, String
  end

  describe "Serialization" do
    before do
      @document = EDoc do
        key :name, String
        key :age, Integer
        key :awesome, Boolean
        key :preferences, Hash
        key :created_at, Time
      end

      @instance = @document.new(
        :name        => 'John Doe',
        :age         => 25,
        :awesome     => true,
        :preferences => {:language => 'Ruby'},
        :created_at  => Time.now.change(:usec => 0)
      )
    end

    context "#serializable_hash with private methods" do
      before do
        @document = EDoc do
          key :name, String
          key :token, String
          attr_reader :calls

          def shout
            name.upcase
          end

        private

          def token
            (@calls ||= []) << :token
            'from private method'
          end

          def secret
            (@calls ||= []) << :secret
          end
        end
        @instance = @document.new(:name => 'John', :token => 'abc')
      end

      it "should ignore private methods given in :methods" do
        hash = @instance.serializable_hash(:methods => [:secret, :shout])
        hash.should_not have_key('secret')
        hash['shout'].should == 'JOHN'
        @instance.calls.should be_nil
      end

      it "should not invoke private methods named by serializable_attributes" do
        @instance.stub(:serializable_attributes).and_return(['name', 'secret'])

        error = nil
        begin
          @instance.serializable_hash
        rescue NoMethodError => e
          error = e
        end

        # Check the calls before touching the error message: on Ruby < 3.3 and
        # JRuby, building it calls #inspect on the receiver, which invokes the
        # private reader of the token key.  raise_error with a message pattern
        # would build it too early.
        @instance.calls.should be_nil
        error.should be_a(NoMethodError)
        error.message.should =~ /private method/
      end

      it "should use the stored value of a key whose reader is private" do
        @instance.serializable_hash['token'].should == 'abc'
        @instance.calls.should be_nil
      end
    end

    context "#serializable_hash" do
      before do
        @user1 = User.new(:name => 'Brandon')
        @user2 = User.new(:name => 'John')
        @item = Item.new(
          :title => 'Serialization',
          :description => 'Make it work like magic!',
          :assignments => [
            Assignment.new(:assigned_by => @user1, :user => @user2)
          ]
        )
      end

      it "should only include specified attributes with :only option" do
        @item.serializable_hash(:only => :title).should == {'title' => 'Serialization'}
      end

      it "should exclude attributes specified with :except option" do
        hash = @item.serializable_hash(:except => :description)
        hash['title'].should_not be_nil
        hash['description'].should be_nil
      end

      it "should add :methods with :only option" do
        @item.serializable_hash(:only => :title, :methods => :a_method).should == {
          'title' => 'Serialization',
          'a_method' => 1
        }
      end

      it "should call #serializable_hash on embedded many docs" do
        @item.serializable_hash.should == {
          'id'          => @item.id,
          'title'       => 'Serialization',
          'description' => 'Make it work like magic!',
          'assignments' => [{'user_id' => @user2.id}]
        }
      end

      context "with :include" do
        before do
          @list = List.new(:title => 'MongoMapper', :items => [@item], :creator => @user1)
        end

        it "should add many association" do
          hash = @list.serializable_hash(:include => :items)
          hash['items'].should be_instance_of(Array)
          hash['items'].first['title'].should == 'Serialization'
        end

        it "should add belongs_to association" do
          hash = @list.serializable_hash(:include => :creator)
          hash['creator'].should == @user1.serializable_hash
        end

        it "should add one association" do
          author_class = Doc do
            key :post_id, ObjectId
          end
          post_class = Doc('Post') do
            one :author, :class => author_class
          end

          author = author_class.new
          hash = post_class.new(:author => author).serializable_hash(:include => :author)
          hash['author'].should == author.serializable_hash
        end

        it "should include multiple associations" do
          hash = @list.serializable_hash(:include => [:items, :creator])
          hash['items'].should be_instance_of(Array)
          hash['creator'].should == @user1.serializable_hash
        end

        it "should include multiple associations with options" do
          hash = @list.serializable_hash(:include => {:creator => {:only => :name}})
          hash['creator'].should == @user1.serializable_hash(:only => :name)
        end
      end
    end

    [:json, :xml].each do |format|
      context format do
        it "should be reversable" do
          serialized = @instance.send("to_#{format}")
          unserialized = @document.send("from_#{format}", serialized)

          @instance.should == unserialized
        end

        it "should allow attribute only filtering" do
          serialized = @instance.send("to_#{format}", :only => [ :age, :name ])
          unserialized = @document.send("from_#{format}", serialized)

          @instance.name.should == unserialized.name
          @instance.age.should == unserialized.age
          unserialized.awesome.should be_falsey
          unserialized.created_at.should be_nil
        end

        it "should allow attribute except filtering" do
          serialized = @instance.send("to_#{format}", :except => [ :age, :name ])
          unserialized = @document.send("from_#{format}", serialized)

          unserialized.name.should be_nil
          unserialized.age.should be_nil
          @instance.awesome.should == unserialized.awesome
        end
      end
    end
  end
end