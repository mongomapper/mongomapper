# frozen_string_literal: true

require 'spec_helper'

describe "Core Extensions" do
  describe "Time" do
    let(:doc) do
      Doc do
        key :created_at, Time
      end
    end

    it "should match the precision of Time types stored in the database" do
      d = doc.create(:created_at => Time.now)
      d.created_at.should == d.reload.created_at
    end
  end

  describe "BigDecimal" do
    let(:doc) do
      Doc do
        key :price, BigDecimal
        key :prices, Array, :typecast => 'BigDecimal'
      end
    end

    it "should be stored as a Decimal128" do
      d = doc.create(:price => '19.99')
      doc.collection.find(:_id => d.id, :price => { :$type => 'decimal' }).count.should == 1
    end

    it "should round trip without losing precision" do
      d = doc.create(:price => '12345678901234567890.12345678901234').reload
      d.price.should be_instance_of(BigDecimal)
      d.price.should == BigDecimal('12345678901234567890.12345678901234')
    end

    it "should have the same value before and after saving when there are too many digits" do
      d = doc.create(:price => BigDecimal('0.' + '6' * 40))
      d.price.should == d.reload.price
    end

    it "should round trip nil" do
      doc.create(:price => nil).reload.price.should be_nil
    end

    it "should typecast arrays" do
      d = doc.create(:prices => ['1.1', 2]).reload
      d.prices.should == [BigDecimal('1.1'), BigDecimal('2')]
      d.prices.each { |price| price.should be_instance_of(BigDecimal) }
    end

    it "should read values stored as other types" do
      d = doc.create
      doc.collection.update_one({ :_id => d.id }, { :$set => { :price => 1.5 } })
      d.reload.price.should be_instance_of(BigDecimal)
      d.price.should == BigDecimal('1.5')
    end

    it "should not be dirty when assigned an equal value" do
      d = doc.create(:price => '19.99').reload
      d.price = '19.990'
      d.should_not be_changed
      d.price = '20'
      d.changes['price'].should == [BigDecimal('19.99'), BigDecimal('20')]
    end

    it "should be queryable and sortable by numeric value" do
      doc.create(:price => '10')
      doc.create(:price => '9.5')
      doc.where(:price.gt => BigDecimal('9.6')).map(&:price).should == [BigDecimal('10')]
      doc.sort(:price).map(&:price).should == [BigDecimal('9.5'), BigDecimal('10')]
    end

    it "should work with the set and increment modifiers" do
      d = doc.create(:price => '1.1')
      d.set(:price => '2.2')
      d.increment(:price => BigDecimal('0.1'))
      d.reload.price.should == BigDecimal('2.3')
    end
  end
end
