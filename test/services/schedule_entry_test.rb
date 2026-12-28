require 'test_helper'

class ScheduleEntryTest < ActiveSupport::TestCase
  test 'durations are hours and minutes' do
    assert_equal [1200, 5400, 5430, nil, nil], ['00:20', '01:30', '01:30:30', '', 'soon'].map { |text| ScheduleEntry.parse_duration(text) }
  end

  test 'turns html into text, and leaves everything else alone' do
    assert_equal "One\n\n- a\n- b", ScheduleEntry.plain_text('<p>One</p><ul><li>a</li><li>b</li></ul>')
    assert_equal 'a < b and **c** <script>', ScheduleEntry.plain_text('a < b and **c** <script>')
    assert_nil ScheduleEntry.plain_text(nil)
  end

  test 'old schedules only have a time' do
    entry = ScheduleEntry.from_xml(create(:conference_with_recordings).schedule_xml).sole
    assert_equal ['testGUID', '2013-07-05 11:00', '2013-07-05', 'eng', 3600], entry.to_h.values_at(:guid, :date, :day, :language, :duration)
  end
end
