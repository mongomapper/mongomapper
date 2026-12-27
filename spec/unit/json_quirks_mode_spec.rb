require 'spec_helper'

describe "ActiveSupport JSON compatibility with the json gem" do
  it "should encode scalars and collections" do
    ActiveSupport::JSON.encode(nil).should == 'null'
    ActiveSupport::JSON.encode(1).should == '1'
    'foo'.to_json.should == '"foo"'
    { 'a' => [1, nil, 'b'] }.to_json.should == '{"a":[1,null,"b"]}'
  end

  it "should keep ActiveSupport's HTML escaping" do
    { '<k>' => '<v>&' }.to_json.should == '{"\u003ck\u003e":"\u003cv\u003e\u0026"}'
  end

  it "should decode scalars and collections" do
    ActiveSupport::JSON.decode('null').should be_nil
    ActiveSupport::JSON.decode('"foo"').should == 'foo'
    ActiveSupport::JSON.decode('{"a":[1,null]}').should == { 'a' => [1, nil] }
  end

  it "should decode through load where ActiveSupport provides it" do
    if ActiveSupport::JSON.respond_to?(:load)
      ActiveSupport::JSON.load('{"a":1}').should == { 'a' => 1 }
    end
  end

  it "should raise ActiveSupport's parse error for invalid JSON" do
    lambda { ActiveSupport::JSON.decode('{') }.should raise_error(ActiveSupport::JSON.parse_error)
  end

  it "should respect parse_json_times" do
    original = ActiveSupport.parse_json_times
    begin
      ActiveSupport.parse_json_times = true
      ActiveSupport::JSON.decode('{"on":"2026-12-25"}').should == { 'on' => Date.new(2026, 12, 25) }
    ensure
      ActiveSupport.parse_json_times = original
    end
  end

  it "should not patch ActiveSupport when the json gem accepts quirks_mode" do
    accepted = begin
      ::JSON.generate(nil, :quirks_mode => true)
      true
    rescue ArgumentError
      false
    end

    if accepted
      ActiveSupport::JSON::Encoding::JSONGemEncoder.ancestors.should_not include(MongoMapper::JSONQuirksMode::Encoder)
      ActiveSupport::JSON.singleton_class.ancestors.should_not include(MongoMapper::JSONQuirksMode::Decoder)
    end
  end

  it "should only raise from detection for unrelated errors" do
    MongoMapper::JSONQuirksMode.rejected? { nil }.should == false
    MongoMapper::JSONQuirksMode.rejected? { raise ArgumentError, 'unknown keyword: quirks_mode' }.should == true
    lambda {
      MongoMapper::JSONQuirksMode.rejected? { raise ArgumentError, 'other' }
    }.should raise_error(ArgumentError, 'other')
  end
end
