require 'spec_helper'
require 'rake'
require 'tmpdir'
require 'mongo_mapper/railtie'

describe MongoMapper::Railtie do
  before do
    @root = Pathname.new(Dir.mktmpdir('mongo_mapper_railtie'))
    Rails.stub(:root).and_return(@root)
  end

  after { FileUtils.remove_entry(@root.to_s) }

  def write_file(path, content)
    @root.join(path).dirname.mkpath
    @root.join(path).open('w') { |file| file.write(content) }
  end

  it "should map exceptions to response statuses" do
    responses = MongoMapper::Railtie.config.action_dispatch.rescue_responses
    responses['MongoMapper::DocumentNotFound'].should == :not_found
    responses['MongoMapper::InvalidKey'].should == :unprocessable_entity
    responses['MongoMapper::InvalidScheme'].should == :unprocessable_entity
    responses['MongoMapper::NotSupported'].should == :unprocessable_entity
  end

  describe "initializers" do
    before { @filter_attributes = MongoMapper.filter_attributes }
    after  { MongoMapper.filter_attributes = @filter_attributes }

    def run_initializer(name, app)
      initializer = MongoMapper::Railtie.instance.initializers.detect { |i| i.name == name }
      initializer.run(app)
    end

    it "should apply config.mongo_mapper settings to MongoMapper" do
      settings = ActiveSupport::OrderedOptions.new
      settings.filter_attributes = [:secret]
      app = double('app', :config => double('config', :mongo_mapper => settings))

      run_initializer('mongo_mapper.set_configs', app)
      MongoMapper.filter_attributes.should == [:secret]
    end

    if Rails.version >= "6.0"
      it "should add the application's filter_parameters to filter_attributes" do
        MongoMapper.filter_attributes = [:secret]
        app = double('app', :config => double('config', :filter_parameters => [:password]))

        run_initializer('mongo_mapper.filter_attributes=', app)
        MongoMapper.filter_attributes.should == [:secret, :password]
      end
    end

    it "should register the deprecator when the application supports it" do
      deprecators = {}
      run_initializer('mongo_mapper.deprecator', double('app', :deprecators => deprecators))
      deprecators[:mongo_mapper].should equal(MongoMapper.deprecator)
    end

    it "should not fail when the application has no deprecators" do
      lambda {
        run_initializer('mongo_mapper.deprecator', double('app'))
      }.should_not raise_error
    end

    it "should connect using config/mongo.yml" do
      write_file('config/mongo.yml', '')
      logger = double('logger')
      Rails.stub(:logger).and_return(logger)

      MongoMapper.should_receive(:setup_with_config_file).with(@root.join('config/mongo.yml'), Rails.env, { :logger => logger })
      run_initializer('mongo_mapper.initialize_database', double('app'))
    end

    it "should not connect without config/mongo.yml" do
      MongoMapper.should_not_receive(:setup_with_config_file)
      run_initializer('mongo_mapper.initialize_database', double('app'))
    end
  end

  describe "rake tasks" do
    # Load the tasks only once: loading the file again would reset its coverage.
    before(:all) do
      @original_rake_application = Rake.application
      Rake.application = Rake::Application.new
      Rake::Task.define_task(:environment)
      MongoMapper::Railtie.instance.send(:run_tasks_blocks, nil)
    end

    after(:all) { Rake.application = @original_rake_application }

    before do
      Rake.application.tasks.each(&:reenable)
      @loaded = []
      stub_const('RAILTIE_SPEC_LOADED', @loaded)
      @users  = double('users collection', :name => 'users')
      @system = double('system collection', :name => 'system.indexes')
      MongoMapper.stub(:database).and_return(double('database', :collections => [@users, @system]))
    end

    def invoke(name)
      Rake::Task[name].invoke
    end

    it "should drop all but the system collections with db:drop" do
      @users.should_receive(:drop).once
      @system.should_not_receive(:drop)
      invoke('db:drop')
    end

    it "should load db/seeds.rb with db:seed" do
      write_file('db/seeds.rb', 'RAILTIE_SPEC_LOADED << :seeds')
      invoke('db:seed')
      @loaded.should == [:seeds]
    end

    it "should load db/indexes.rb with db:index" do
      write_file('db/indexes.rb', 'RAILTIE_SPEC_LOADED << :indexes')
      invoke('db:index')
      @loaded.should == [:indexes]
    end

    it "should not fail when there are no seeds or indexes" do
      lambda {
        invoke('db:seed')
        invoke('db:index')
      }.should_not raise_error
    end

    it "should seed without dropping with db:setup" do
      write_file('db/seeds.rb', 'RAILTIE_SPEC_LOADED << :seeds')
      @users.should_not_receive(:drop)
      invoke('db:setup')
      @loaded.should == [:seeds]
    end

    it "should drop before seeding with db:reseed" do
      write_file('db/seeds.rb', 'RAILTIE_SPEC_LOADED << :seeds')
      @users.should_receive(:drop).once { @loaded << :drop }
      invoke('db:reseed')
      @loaded.should == [:drop, :seeds]
    end

    it "should clear the test database and reconnect with test:prepare" do
      MongoMapper.should_receive(:connect).with('test').ordered
      @users.should_receive(:drop).once.ordered
      MongoMapper.should_receive(:connect).with(Rails.env).ordered
      @system.should_not_receive(:drop)
      invoke('test:prepare')
    end
  end
end
