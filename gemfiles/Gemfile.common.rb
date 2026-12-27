# frozen_string_literal: true

source 'https://rubygems.org'

gem 'rake'
gem 'multi_json', '~> 1.2'

if RUBY_PLATFORM != "java"
  gem 'simplecov', :require => false
  gem 'simplecov-lcov', :require => false
end

if RUBY_VERSION >= '4.1'
  # railties < 7.1 depends on the tsort gem without declaring it, which has been extracted as a bundled gem since Ruby 4.1.
  gem 'tsort'
end

group :test do
  gem 'test-unit',      '~> 3.0'
  gem 'rspec',          '>= 3.8.0'
  gem 'timecop',        '>= 0.9.4'
  gem 'rack-test',      '~> 0.5'
  gem 'generator_spec', '~> 0.9'
  gem 'globalid'

  if RUBY_ENGINE == "ruby" && RUBY_VERSION >= '2.3'
    platforms :mri do
      gem 'byebug'
    end
  end
end
