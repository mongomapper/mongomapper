# frozen_string_literal: true

require 'spec_helper'
require 'rails/generators'
require 'rails/generators/test_case'
require 'rails/generators/mongo_mapper/config/config_generator'

describe MongoMapper::Generators::ConfigGenerator do
  include GeneratorSpec::TestCase

  destination File.expand_path('../../tmp', File.dirname(__FILE__))
  before do
    prepare_destination
  end

  it 'mongo.yml are properly created' do
    run_generator
    assert_file 'config/mongo.yml', /#{File.basename(destination_root)}/
  end

  it 'mongo.yml are properly created with defined database_name' do
    run_generator %w{dummy}
    assert_file 'config/mongo.yml', /dummy/
  end

  it 'mongo.yml are properly created with the name of the Rails application' do
    app = Rails::Application.allocate
    app.stub(:class).and_return(double('application class', :name => 'ShinyBlog::Application'))
    Rails.stub(:application).and_return(app)

    run_generator
    assert_file 'config/mongo.yml', /database: shiny_blog_development/
  end

end
