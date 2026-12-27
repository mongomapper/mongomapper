# frozen_string_literal: true

$:.unshift(File.expand_path('../../lib', __FILE__))

require 'rubygems'
require 'bundler/setup'

# Start SimpleCov before Bundler.require: the gemspec makes Bundler load
# mongo_mapper itself, and files loaded before SimpleCov starts are not tracked.
#
#   COVERAGE=true    HTML report in coverage/
#   COVERAGE_LCOV=1  coverage/lcov.info, uploaded to Coveralls by CI
if RUBY_PLATFORM != "java"
  coverage_lcov = ENV['COVERAGE_LCOV'] == '1'

  if coverage_lcov || ENV['COVERAGE']
    require 'simplecov'

    if coverage_lcov
      require 'simplecov-lcov'
      SimpleCov::Formatter::LcovFormatter.config do |c|
        c.report_with_single_file = true
        c.single_report_path = 'coverage/lcov.info'
      end
      SimpleCov.formatter = SimpleCov::Formatter::LcovFormatter
    end

    SimpleCov.start do
      # Leading slash: a bare 'spec' would also filter out plugins/inspect.rb
      add_filter '/spec/'
      add_filter '/rakelib/'
      # Bundler evaluates the gemspec, which requires version.rb, before any
      # code here can run, so its two lines can never be measured.
      add_filter '/lib/mongo_mapper/version.rb'
      # ERB source for the model generator, not Ruby that gets loaded.
      add_filter '/templates/'
      # Report files that no spec loads as uncovered instead of omitting them.
      track_files 'lib/**/*.rb'
      add_group 'Core',         'lib/mongo_mapper'
      add_group 'Rails',        'lib/rails'
      add_group 'Extensions',   'lib/mongo_mapper/extensions'
      add_group 'Plugins',      'lib/mongo_mapper/plugins'
      add_group 'Associations', 'lib/mongo_mapper/plugins/associations'
    end
  end
end

# workaround for https://github.com/jruby/jruby/issues/6547
if RUBY_PLATFORM == 'java'
  require 'i18n/backend'
  require 'i18n/backend/simple'
end

Bundler.require(:default)
require 'fileutils'
require 'timecop'
require "generator_spec/test_case"

if RUBY_ENGINE == "ruby" && RUBY_VERSION >= '2.3'
  require 'byebug'
end

require 'mongo_mapper'

GlobalID.app = 'MongoMapper'

def Doc(name='Class', &block)
  klass = Class.new
  klass.class_eval do
    include MongoMapper::Document

    if name
      class_eval "def self.name; '#{name}' end"
      class_eval "def self.to_s; '#{name}' end"
    else
      set_collection_name :test
    end
  end

  klass.class_eval(&block) if block_given?
  klass.collection.drop
  klass
end

def EDoc(name='Class', &block)
  klass = Class.new do
    include MongoMapper::EmbeddedDocument

    if name
      class_eval "def self.name; '#{name}' end"
      class_eval "def self.to_s; '#{name}' end"
    end
  end

  klass.class_eval(&block) if block_given?
  klass
end

def Subclass(super_class, name='Subclass', &block)
  klass = Class.new(super_class) do
    if name
      class_eval "def self.name; '#{name}' end"
      class_eval "def self.to_s; '#{name}' end"
    end
  end

  klass.class_eval(&block) if block_given?
  klass
end

def drop_indexes(klass)
  klass.collection.indexes.drop_all if klass.database.collection_names.include?(klass.collection.name)
end

log_dir = File.expand_path('../../log', __FILE__)
FileUtils.mkdir_p(log_dir) unless File.exist?(log_dir)
logger = Logger.new(log_dir + '/test.log')

Mongo::Logger.logger = logger

MongoMapper.connection = Mongo::Client.new(['127.0.0.1:27017'], :database => 'test')
MongoMapper.database.collections.each { |c| c.indexes.drop_all }
Dir[File.dirname(__FILE__) + "/support/**/*.rb"].each {|f| require f}

RSpec.configure do |config|
  config.example_status_persistence_file_path = "./spec/examples.txt"

  config.expect_with :rspec do |c|
    c.syntax = :should
  end

  config.mock_with :rspec do |mocks|
    mocks.syntax = :should
  end

  config.around(:each, :without_connection) do |example|
    old, MongoMapper.connection = MongoMapper.connection, nil
    example.run
    MongoMapper.connection = old
  end

  def suppress_stderr
    begin
      original_stderr = $stderr.clone
      $stderr.reopen(File.new('/dev/null', 'w'))
      retval = yield
    rescue Exception => e
      $stderr.reopen(original_stderr)
      raise e
    ensure
      $stderr.reopen(original_stderr)
    end
    retval
  end
end
