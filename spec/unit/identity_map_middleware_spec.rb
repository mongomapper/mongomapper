# frozen_string_literal: true

require 'spec_helper'
require 'rack/test'

module IdentityMapSpec
  describe "IdentityMapMiddleware" do
    include Rack::Test::Methods

    def app
      @app ||= Rack::Builder.new do
        use MongoMapper::Middleware::IdentityMap

        map "/" do
          run lambda {|env| [200, {}, []] }
        end

        map "/fail" do
          run lambda {|env| raise "FAIL!" }
        end
      end.to_app
    end

    before do
      @enabled = MongoMapper::Plugins::IdentityMap.enabled
      MongoMapper::Plugins::IdentityMap.enabled = false
    end

    after do
      MongoMapper::Plugins::IdentityMap.enabled = @enabled
    end

    it "should delegate" do
      called = false
      mw = MongoMapper::Middleware::IdentityMap.new lambda { |env|
        called = true
        [200, {}, nil]
      }
      mw.call({})
      called.should be_truthy
    end

    it "should enable identity map during delegation" do
      mw = MongoMapper::Middleware::IdentityMap.new lambda { |env|
        MongoMapper::Plugins::IdentityMap.should be_enabled
        [200, {}, nil]
      }
      mw.call({})
    end

    class Enum < Struct.new(:iter)
      def each(&b)
        iter.call(&b)
      end
    end

    it "should enable IM for body each" do
      mw = MongoMapper::Middleware::IdentityMap.new lambda { |env|
        [200, {}, Enum.new(lambda { |&b|
          MongoMapper::Plugins::IdentityMap.should be_enabled
          b.call "hello"
        })]
      }
      body = mw.call({}).last
      body.each { |x| x.should eql('hello') }
    end

    it "should disable IM after body close" do
      mw = MongoMapper::Middleware::IdentityMap.new lambda { |env| [200, {}, []] }
      body = mw.call({}).last
      MongoMapper::Plugins::IdentityMap.should be_enabled
      body.close
      MongoMapper::Plugins::IdentityMap.should_not be_enabled
    end

    it "should clear IM after body close" do
      mw = MongoMapper::Middleware::IdentityMap.new lambda { |env| [200, {}, []] }
      body = mw.call({}).last

      MongoMapper::Plugins::IdentityMap.repository['hello'] = 'world'
      MongoMapper::Plugins::IdentityMap.repository.should_not be_empty

      body.close

      MongoMapper::Plugins::IdentityMap.repository.should be_empty
    end

    context "with a successful request" do
      it "should clear the identity map" do
        # for some reason, body.close gets called twice - once in rack-2.2.3/lib/rack/response.rb:281
        # the other time rack-test-0.8.3/lib/rack/mock_session.rb:32
        # use at_least(:twice) here to handle the error happening more than twice
        MongoMapper::Plugins::IdentityMap.should_receive(:clear).at_least(:twice)
        get '/'
      end
    end

    context "when the request raises an error" do
      # Records the identity map state seen by the app, then raises.
      def failing_middleware(error)
        MongoMapper::Middleware::IdentityMap.new lambda { |env|
          MongoMapper::Plugins::IdentityMap.should be_enabled
          MongoMapper::Plugins::IdentityMap.repository['hello'] = 'world'
          raise error
        }
      end

      it "should clear the identity map before and after the request" do
        MongoMapper::Plugins::IdentityMap.should_receive(:clear).twice
        get '/fail' rescue nil
      end

      it "should re-raise the original exception" do
        error = RuntimeError.new("FAIL!")
        raised = begin
          failing_middleware(error).call({})
          nil
        rescue => e
          e
        end
        raised.should equal(error)
      end

      it "should leave the identity map disabled if it was disabled" do
        lambda { failing_middleware(RuntimeError.new("FAIL!")).call({}) }.should raise_error("FAIL!")
        MongoMapper::Plugins::IdentityMap.should_not be_enabled
      end

      it "should leave the identity map enabled if it was enabled" do
        MongoMapper::Plugins::IdentityMap.enabled = true
        lambda { failing_middleware(RuntimeError.new("FAIL!")).call({}) }.should raise_error("FAIL!")
        MongoMapper::Plugins::IdentityMap.should be_enabled
      end

      it "should empty the repository" do
        lambda { failing_middleware(RuntimeError.new("FAIL!")).call({}) }.should raise_error("FAIL!")
        MongoMapper::Plugins::IdentityMap.repository.should be_empty
      end

      it "should clean up after exceptions that are not StandardErrors" do
        lambda { failing_middleware(NotImplementedError.new("FAIL!")).call({}) }.should raise_error(NotImplementedError)
        MongoMapper::Plugins::IdentityMap.should_not be_enabled
        MongoMapper::Plugins::IdentityMap.repository.should be_empty
      end
    end
  end
end
