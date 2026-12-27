# encoding: UTF-8
# frozen_string_literal: true

require File.expand_path('../lib/mongo_mapper/version', __FILE__)

Gem::Specification.new do |s|
  s.name               = 'mongo_mapper'
  s.homepage           = 'http://mongomapper.com'
  s.summary            = 'A Ruby Object Mapper for Mongo'
  s.description        = 'MongoMapper is a Object-Document Mapper for Ruby and Rails'
  s.require_path       = 'lib'
  s.license            = 'MIT'
  s.authors            = ['John Nunemaker', 'Chris Heald', 'Scott Taylor']
  s.email              = ['nunemaker@gmail.com', 'cheald@gmail.com', 'scott@railsnewbie.com']
  s.executables        = ['mmconsole']
  s.version            = MongoMapper::Version
  s.platform           = Gem::Platform::RUBY
  s.files              = Dir.glob("{bin,examples,lib,spec}/**/*") + %w[LICENSE UPGRADES README.md]
  s.metadata = {
    "bug_tracker_uri"   => "https://github.com/mongomapper/mongomapper/issues",
    "changelog_uri"     => "https://github.com/mongomapper/mongomapper/releases/tag/v#{s.version}",
    "documentation_uri" => "https://www.rubydoc.info/gems/mongomapper/#{s.version}",
    "source_code_uri"   => "https://github.com/mongomapper/mongomapper/tree/v#{s.version}"
  }

  # The latest Mongo driver doesn't support MongoDB 4.2.
  mongo_version = ENV['MONGO_DRIVER_VERSION'].to_s
  mongo_version = '~> 2.0' if mongo_version == ''

  s.add_dependency 'mongo',         mongo_version
  s.add_dependency 'plucky',        '~> 0.8.0'

  s.add_dependency 'activesupport', '>= 5.0'
  s.add_dependency 'activemodel',   ">= 5.0"
  s.add_dependency 'activemodel-serializers-xml', "~> 1.0"

  s.add_dependency 'rexml'
end
