# frozen_string_literal: true

require 'spec_helper'

describe 'Shardable' do
  describe 'shard_key_fields' do
    it 'returns declared field names' do
      ShardedModel.shard_key_fields.should == ['first_name']
    end
  end

  describe 'shard_key_filter' do
    context 'new record' do
      let(:document) { ShardedModel.new(first_name: 'John', last_name: 'Smith') }

      it 'returns current values' do
        document.shard_key_filter.should == { 'first_name' => 'John' }
      end
    end

    context 'persisted record' do
      let(:document) { ShardedModel.create!(first_name: 'John', last_name: 'Smith') }

      before do
        document.first_name = 'William'
      end

      it 'returns persisted values' do
        document.shard_key_filter.should == { 'first_name' => 'John' }
      end
    end
  end

  context 'creating new document' do
    let(:document) { ShardedModel.new(first_name: 'John', last_name: 'Smith') }

    it 'inserts new document' do
      lambda { document.save! }.should change { ShardedModel.count }.by(1)

      persisted = ShardedModel.find(document.id)
      persisted.first_name.should == 'John'
      persisted.last_name.should == 'Smith'
    end
  end

  context 'updating persisted document' do
    let(:document) { ShardedModel.create!(first_name: 'John', last_name: 'Smith') }

    before do
      document.first_name = 'William'
    end

    it 'updates persisted document' do
      lambda { document.save! }.should_not change { ShardedModel.count }

      persisted = ShardedModel.find(document.id)
      persisted.first_name.should == 'William'
      persisted.last_name.should == 'Smith'
    end
  end

  context 'updating persisted document with partial updates' do
    let(:document) { ShardedModel.create!(first_name: 'John', last_name: 'Smith') }

    before { ShardedModel.partial_updates = true }
    after  { ShardedModel.partial_updates = false }

    def should_update_with_filter(filter)
      collection = double('collection')
      document.stub(:collection).and_return(collection)
      collection.should_receive(:update_one).with(filter, anything, anything)
      document.save!
    end

    it 'includes the shard key in the update filter' do
      document.last_name = 'Jones'
      should_update_with_filter(:_id => document.id, 'first_name' => 'John')
    end

    it 'filters on the persisted value when the shard key changes' do
      document.first_name = 'William'
      should_update_with_filter(:_id => document.id, 'first_name' => 'John')
    end

    it 'updates the persisted document' do
      document.first_name = 'William'
      lambda { document.save! }.should_not change { ShardedModel.count }

      persisted = ShardedModel.find(document.id)
      persisted.first_name.should == 'William'
      persisted.last_name.should == 'Smith'

      document.last_name = 'Jones'
      document.save!
      ShardedModel.find(document.id).last_name.should == 'Jones'
    end
  end
end
