require 'test_helper'
require 'rake'

class EventsTaskTest < ActiveSupport::TestCase
  setup do
    Rake.application.rake_require 'tasks/events'
    Rake::Task.define_task(:environment)
  end

  teardown do
    Rake::Task['voctoweb:events:update_languages'].reenable
  end

  test 'update_languages rake task fills missing languages' do
    event = create(:recording, language: 'fra').event
    event.update_columns(audio_languages: [])
    create(:event)

    assert_output(/Updated languages of 1 events/) do
      Rake::Task['voctoweb:events:update_languages'].invoke
    end
    assert_equal %w[fra], event.reload.audio_languages
  end
end
