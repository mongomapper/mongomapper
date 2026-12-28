# frozen_string_literal: true

require 'spec_helper'

describe "Dirty" do
  before do
    @document = Doc {
      key :phrase, String
      key :paragraph, String, :alias => :para
    }
  end

  context "marking changes" do
    it "should have the changed? methods" do
      obj = @document.new
      obj.should respond_to(:changed?)
      obj.should respond_to(:phrase_changed?)
      obj.should respond_to(:paragraph_changed?)
    end

    it "should not happen if there are none" do
      doc = @document.new
      doc.phrase_changed?.should be_falsey
      doc.phrase_change.should be_nil
    end

    it "should happen when change happens" do
      doc = @document.new
      doc.phrase = 'Golly Gee Willikers Batman'
      doc.phrase_changed?.should be_truthy
      doc.phrase_was.should be_nil
      doc.phrase_change.should == [nil, 'Golly Gee Willikers Batman']
    end

    it "should happen when initializing" do
      doc = @document.new(:phrase => 'Foo')
      doc.changed?.should be_truthy
    end

    it "should clear changes on save" do
      doc = @document.new
      doc.phrase = 'Golly Gee Willikers Batman'
      doc.phrase_changed?.should be_truthy
      doc.save
      doc.phrase_changed?.should_not be_truthy
      doc.phrase_change.should be_nil
    end

    it "should clear changes on save!" do
      doc = @document.new
      doc.phrase = 'Golly Gee Willikers Batman'
      doc.phrase_changed?.should be_truthy
      doc.save!
      doc.phrase_changed?.should_not be_truthy
      doc.phrase_change.should be_nil
    end

    it "should not happen when loading from database" do
      doc = @document.create(:phrase => 'Foo')
      @document.any_instance.should_receive(:attribute_will_change!).never
      @document.any_instance.should_receive(:attribute_changed?).never
      doc = @document.find(doc.id)
      doc.changed?.should be_falsey
    end

    it "should not happen when reloading from database" do
      doc = @document.create(:phrase => 'Foo')
      doc = @document.find(doc.id)

      doc.changed?.should be_falsey
      doc.phrase = 'Fart'
      doc.changed?.should be_truthy
      doc.reload
      doc.changed?.should be_falsey
    end

    it "should clear changes on reload! when the document inherits one" do
      base = Class.new do
        def reload!
          :reloaded
        end
      end
      document = Class.new(base) do
        include MongoMapper::Document
        set_collection_name 'test'
        key :phrase, String
      end

      doc = document.new(:phrase => 'Foo')
      doc.changed?.should be_truthy
      doc.reload!.should == :reloaded
      doc.changed?.should be_falsey
    end

    it "should happen if changed after loading from database" do
      doc = @document.create(:phrase => 'Foo')
      doc.reload
      doc.changed?.should be_falsey
      doc.phrase = 'Bar'
      doc.changed?.should be_truthy
    end

    it "should happen with aliased keys" do
      doc = @document.create(:paragraph => 'Wibbly')
      doc.paragraph = "Wobbly"
      doc.changed?.should be_truthy
      doc.paragraph_changed?.should be_truthy
    end
  end

  context "blank new value and type integer" do
    it "should not mark changes" do
      @document.key :age, Integer

      [nil, ''].each do |value|
        doc = @document.new
        doc.age = value
        doc.age_changed?.should be_falsey
        doc.age_change.should be_nil
      end
    end
  end

  context "blank new value and type float" do
    it "should not mark changes" do
      @document.key :amount, Float

      [nil, ''].each do |value|
        doc = @document.new
        doc.amount = value
        doc.amount_changed?.should be_falsey
        doc.amount_change.should be_nil
      end
    end
  end

  context "changed?" do
    it "should be true if key changed" do
      doc = @document.new
      doc.phrase = 'A penny saved is a penny earned.'
      doc.changed?.should be_truthy
    end

    it "should be false if no keys changed" do
      @document.new.changed?.should be_falsey
    end

    it "should not raise when key name is 'value'" do
      @document.key :value, Integer

      doc = @document.new
      doc.value_changed?.should be_falsey
    end

    it "should be false if the same ObjectId was assigned in String format" do
      @document.key :doc_id, ObjectId

      doc = @document.create!(:doc_id => BSON::ObjectId.new)
      doc.changed?.should be_falsey
      doc.doc_id = doc.doc_id.to_s
      doc.changed?.should be_falsey
    end
  end

  context "changes" do
    it "should be empty hash if no changes" do
      @document.new.changes.should == {}
    end

    it "should be hash of keys with values of changes if there are changes" do
      doc = @document.new
      doc.phrase = 'A penny saved is a penny earned.'
      doc.changes['phrase'].should == [nil, 'A penny saved is a penny earned.']
    end
  end

  context "changed" do
    it "should be empty array if no changes" do
      @document.new.changed.should == []
    end

    it "should be array of keys that have changed if there are changes" do
      doc = @document.new
      doc.phrase = 'A penny saved is a penny earned.'
      doc.changed.should == ['phrase']
    end
  end

  context "will_change!" do
    it "should mark changes" do
      doc = @document.create(:phrase => +'Foo')

      doc.phrase << 'bar'
      doc.phrase_changed?.should be_falsey

      doc.phrase_will_change!
      doc.phrase_changed?.should be_truthy
      doc.phrase_change.should == ['Foobar', 'Foobar']

      doc.phrase << '!'
      doc.phrase_changed?.should be_truthy
      doc.phrase_change.should == ['Foobar', 'Foobar!']
    end
  end

  context "changing a foreign key through association" do
    it "should mark changes" do
      project_class = Doc do
        key :name, String
      end

      milestone_class = Doc do
        key :project_id, ObjectId
        key :name, String
      end
      milestone_class.belongs_to :project, :class => project_class

      milestone = milestone_class.create(:name => 'Launch')
      milestone.project = project_class.create(:name => 'Harmony')
      milestone.changed?.should be_truthy
      milestone.changed.should == %w(project_id)
    end
  end

  context "save with an invalid document" do
    it "should not clear changes" do
      validated_class = Doc do
        key :name, String
        key :required, String, :required=>true
      end
      validated_doc = validated_class.new
      validated_doc.name = "I'm a changin"
      validated_doc.save
      validated_doc.changed?.should be_truthy

      validated_doc.required = 1
      validated_doc.save
      validated_doc.changed?.should be_falsey
    end
  end

  context "changing an already changed attribute" do
    it "should preserve the original value" do
      doc = @document.create(:a=>"b")
      doc.a = "c"
      doc.a_change.should == ["b","c"]
      doc.a = "d"
      doc.a_change.should == ["b","d"]
    end

    # TODO: ? Is this consistent with how ActiveRecord now works with changes?
    # it "should reset changes when set back to the original value" do
    #   doc = @document.create(:a=>"b")
    #   doc.a = "c"
    #   doc.a = "b"
    #   doc.changed?.should be_falsey
    # end
  end

  context "reset_attribute!" do
    it "should reset the attribute back to the previous value" do
      doc = @document.create(:a=>"b")
      doc.a = "c"
      if doc.respond_to?(:restore_a!)
        doc.restore_a!
      else
        doc.reset_a!
      end
      doc.changed?.should be_falsey
      doc.a.should == "b"
    end
    it "should reset the attribute back to the original value after several changes" do
      doc = @document.create(:a=>"b")
      doc.a = "c"
      doc.a = "d"
      doc.a = "e"
      if doc.respond_to?(:restore_a!)
        doc.restore_a!
      else
        doc.reset_a!
      end
      doc.changed?.should be_falsey
      doc.a.should == "b"
    end
  end

  context "previous_changes" do
    it "should reflect previously committed change" do
      doc = @document.create(:a=>"b")
      doc.a = "c"
      changes = doc.changes
      doc.save!
      doc.previous_changes.should == changes
      doc.previous_changes["a"].should == ["b", "c"]
    end

    it "should not include attributes loaded from db" do
      doc = @document.create(:a => "b")
      @document.find(doc.id).previous_changes.should be_blank
    end
  end

  context "Document having Array key with typecast option" do
    before do
      @author_id = BSON::ObjectId.new
      @doc = Doc('Book') { key :author_ids, Array, typecast: "ObjectId" }
      @doc.plugin MongoMapper::Plugins::Dirty
      @book = @doc.create!(author_ids: [@author_id])
    end

    context "changed" do
      it "should be empty if assigned the same array" do
        @book.author_ids = [@author_id]
        @book.changed.should be_empty
      end

      it "should be empty if assigned the same but before-typecasted array" do
        @book.author_ids = [@author_id.to_s]
        @book.changed.should be_empty
      end
    end
  end

  context "assigning values which are stored in a different form" do
    # Reloads, so the current value has been cast from its stored form.
    def stored(doc_class, attributes)
      doc_class.find(doc_class.create!(attributes).id)
    end

    def doc_with_key(*key_arguments)
      Doc('Product') { key(*key_arguments) }.tap { |doc| doc.plugin MongoMapper::Plugins::Dirty }
    end

    def with_id(embedded, id)
      embedded.tap { |e| e.id = id }
    end

    context "with a Set key" do
      before { @product = stored(doc_with_key(:tags, Set), :tags => Set.new(%w[a b])) }

      it "should not be changed by an equal Set" do
        @product.tags = Set.new(%w[a b])
        @product.changed?.should be(false)
        @product.changes.should == {}
      end

      it "should not be changed by an equal Set in a different order" do
        @product.tags = Set.new(%w[b a])
        @product.changed?.should be(false)
      end

      it "should not be changed by an Array of the same values" do
        @product.tags = %w[a b a]
        @product.changed?.should be(false)
      end

      it "should not be changed by assigning its own value" do
        @product.tags = @product.tags
        @product.changed?.should be(false)
      end

      it "should be changed by a different Set" do
        @product.tags = Set.new(%w[a c])
        @product.changes.should == {'tags' => [Set.new(%w[a b]), Set.new(%w[a c])]}
      end

      it "should be changed by nil" do
        @product.tags = nil
        @product.changes.should == {'tags' => [Set.new(%w[a b]), Set.new]}
      end

      it "should not be changed when an empty Set is assigned nil" do
        product = stored(doc_with_key(:tags, Set), {})
        product.tags = nil
        product.changed?.should be(false)
      end
    end

    context "with a custom type key" do
      before do
        @money = Class.new do
          attr_reader :cents

          def self.to_mongo(value)
            value.is_a?(self) ? value.cents : value
          end

          def self.from_mongo(value)
            value.nil? || value.is_a?(self) ? value : new(value)
          end

          def initialize(cents)
            @cents = cents
          end

          def ==(other)
            other.class == self.class && other.cents == cents
          end
        end
        @doc = doc_with_key(:price, @money)
        @product = stored(@doc, :price => @money.new(500))
      end

      it "should not be changed by an equal value" do
        @product.price = @money.new(500)
        @product.changed?.should be(false)
      end

      it "should not be changed by the stored form of the same value" do
        @product.price = 500
        @product.changed?.should be(false)
      end

      it "should be changed by a different value" do
        @product.price = @money.new(600)
        @product.changes.should == {'price' => [@money.new(500), @money.new(600)]}
      end

      it "should be changed to and from nil" do
        @product.price = nil
        @product.changed.should == %w[price]

        product = stored(@doc, {})
        product.price = @money.new(500)
        product.changed.should == %w[price]
      end

      it "should compare the elements of a typecast Array" do
        MoneyForDirtySpec = @money
        begin
          doc = doc_with_key(:prices, Array, :typecast => 'MoneyForDirtySpec')
          product = stored(doc, :prices => [@money.new(1), @money.new(2)])

          product.prices = [@money.new(1), @money.new(2)]
          product.changed?.should be(false)
          product.prices = [@money.new(2), @money.new(1)]
          product.changed.should == %w[prices]
        ensure
          Object.send(:remove_const, :MoneyForDirtySpec)
        end
      end
    end

    context "with an embedded document key" do
      before do
        @pet = EDoc('Pet') do
          key :name, String
          key :toys, Array
        end
        @doc = doc_with_key(:pet, @pet)
        @owner = stored(@doc, :pet => @pet.new(:name => 'Koda', :toys => %w[ball]))
        @id = @owner.pet.id
      end

      it "should not be changed by assigning its own value" do
        @owner.pet = @owner.pet
        @owner.changed?.should be(false)
      end

      it "should not be changed by one with the same id and contents" do
        @owner.pet = with_id(@pet.new(:name => 'Koda', :toys => %w[ball]), @id)
        @owner.changed?.should be(false)
      end

      it "should not be changed by a hash with the same id and contents" do
        @owner.pet = {'_id' => @id, 'name' => 'Koda', 'toys' => %w[ball]}
        @owner.changed?.should be(false)
      end

      it "should be changed by one with the same id and different contents" do
        @owner.pet = with_id(@pet.new(:name => 'Rex', :toys => %w[ball]), @id)
        @owner.changed.should == %w[pet]
        @owner.changes['pet'].map(&:name).should == %w[Koda Rex]
      end

      it "should be changed by one with the same id and different nested contents" do
        @owner.pet = with_id(@pet.new(:name => 'Koda', :toys => %w[ball rope]), @id)
        @owner.changed.should == %w[pet]
      end

      it "should be changed by one with a different id and the same contents" do
        @owner.pet = @pet.new(:name => 'Koda', :toys => %w[ball])
        @owner.changed.should == %w[pet]
      end

      it "should be changed to and from nil" do
        @owner.pet = nil
        @owner.changed.should == %w[pet]

        owner = stored(@doc, {})
        owner.pet = @pet.new(:name => 'Koda')
        owner.changed.should == %w[pet]
      end

      it "should use the equality the class defines" do
        @pet.class_eval do
          def ==(other)
            other.is_a?(self.class) && other.name == name
          end
        end

        @owner.pet = @pet.new(:name => 'Koda')
        @owner.changed?.should be(false)
        @owner.pet = with_id(@pet.new(:name => 'Rex'), @id)
        @owner.changed.should == %w[pet]
      end
    end

    [Array, Set].each do |collection|
      context "with #{collection == Array ? 'an' : 'a'} #{collection} of embedded documents" do
        before do
          PetForDirtySpec = EDoc('PetForDirtySpec') { key :name, String }
          @doc = doc_with_key(:pets, collection, :typecast => 'PetForDirtySpec')
          @owner = stored(@doc, :pets => collection.new([pet('Koda'), pet('Rex')]))
          @ids = @owner.pets.map(&:id)
        end

        after { Object.send(:remove_const, :PetForDirtySpec) }

        def pet(name)
          PetForDirtySpec.new(:name => name)
        end

        it "should not be changed by the same documents" do
          @owner.pets = collection.new([with_id(pet('Koda'), @ids[0]), with_id(pet('Rex'), @ids[1])])
          @owner.changed?.should be(false)
        end

        it "should be changed when one has the same id and different contents" do
          @owner.pets = collection.new([with_id(pet('Koda'), @ids[0]), with_id(pet('Max'), @ids[1])])
          @owner.changed.should == %w[pets]
        end

        it "should be changed when one is removed" do
          @owner.pets = collection.new([with_id(pet('Koda'), @ids[0])])
          @owner.changed.should == %w[pets]
        end
      end
    end
  end

  context "Embedded documents" do
    before do
      @edoc = EDoc('Duck') { key :name, String }
      @edoc.plugin MongoMapper::Plugins::Dirty
      @document = Doc('Long') { key :name, String }
      @document.many :ducks, :class=>@edoc
      @doc = @document.new
      @duck = @doc.ducks.build
    end

    it "should track changes" do
      @duck.name = "hi"
      @duck.changed?.should be_truthy
    end

    it "should clear changes when saved" do
      @duck.name = "hi"
      @duck.changed?.should be_truthy
      @duck.save!
      @duck.changed?.should_not be_truthy
    end

    it "should clear changes when the parent is saved" do
      @duck.name = "hi"
      @duck.changed?.should be_truthy
      @doc.save!
      @duck.changed?.should_not be_truthy
    end

    context "with nested embedded documents" do
      before do
        @inner_edoc = EDoc('Dong') {key :name, String}
        @inner_edoc.plugin MongoMapper::Plugins::Dirty
        @edoc.many :dongs, :class=>@inner_edoc
        @dong = @duck.dongs.build
      end

      it "should track changes" do
        @dong.name = "hi"
        @dong.changed?.should be_truthy
      end

      it "should clear changes when the root saves" do
        @dong.name = "hi"
        @dong.changed?.should be_truthy
        @doc.save!
        @dong.changed?.should be_falsey
      end
    end
  end

  context "respond_to? and blank checks" do
    before do
      pet = EDoc('Pet') { key :name, String }
      @document.key :owner_id, ObjectId
      @document.many :pets, :class => pet
      @document.one :mascot, :class => pet
      @doc = @document.new(:phrase => 'hi')
    end

    it "should be present without serializing the document" do
      @doc.should_not_receive(:to_mongo)
      @doc.should_not_receive(:attributes)
      @doc.present?.should be(true)
      @doc.blank?.should be(false)
      @doc.presence.should equal(@doc)
      @doc.respond_to?(:not_a_method).should be(false)
    end

    it "should still honour a user defined empty?" do
      @document.class_eval { def empty?; true; end }
      @doc.present?.should be(false)
    end

    it "should match the names in attributes" do
      names = %w(_id phrase paragraph para owner_id pets mascot dashed-name missing empty?)
      check = lambda do |doc|
        names.each do |name|
          [name, doc.send(:attribute_method?, name)].should == [name, doc.attributes.include?(name)]
        end
      end

      check.call(@doc)
      check.call(@document.new('dashed-name' => 'y', :paragraph => 'x', :pets => [{:name => 'a'}], :mascot => {:name => 'b'}))
    end

    it "should respond to dynamic keys that have a value" do
      @doc[:nickname] = 'Bob'
      @doc.should respond_to(:nickname)
      @doc.nickname.should == 'Bob'
    end

    it "should work with static keys" do
      @document.static_keys = true
      @doc.present?.should be(true)
      @doc.respond_to?(:missing).should be(false)
    end
  end
end
