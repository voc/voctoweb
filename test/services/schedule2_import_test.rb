require 'test_helper'

class Schedule2ImportTest < ActiveSupport::TestCase
  ALICE = '11111111-1111-4111-8111-111111111111'.freeze
  OTHER_ALICE = '22222222-2222-4222-8222-222222222222'.freeze

  setup do
    @conference = create(:conference, schedule_state: 'downloaded', schedule_url: 'https://hub.example/schedule.v2.json')
    @event = create(:event, conference: @conference, guid: 'event-1', original_language: 'eng', link: 'https://old.example', metadata: { 'remote_id' => '42' })
  end

  def talk(**extra)
    { guid: 'event-1', title: 'Talk', subtitle: nil, abstract: '', description: nil, slug: 'talk', start: '2026-12-28T10:00:00+01:00',
      url: 'https://hub.example/event/talk/', languages: ['de'], participants: [{ guid: ALICE, name: 'Alice', role: 'SPEAKER' }],
      links: [], attachments: [] }.merge(extra)
  end

  def person(guid, name = 'Alice', links: [])
    { guid: guid, name: name, biography: 'bio', links: links, url: "https://hub.example/profile/#{guid}/" }
  end

  def schedule(events: [talk], persons: [person(ALICE)])
    @conference.update!(schedule_xml: { schedule: { baseUrl: 'https://hub.example/hub/', events: events, persons: persons } }.to_json)
  end

  def info
    @conference.schedule_parser.event_info_by_guid['event-1']
  end

  def import
    ScheduleApplyWorker.new.perform(@conference.id, [@event.id])
    @event.reload
  end

  test 'descriptions per language become a text in the language of the talk' do
    schedule(events: [talk(description: { en: 'English', de: 'Deutsch' })])
    assert_equal 'Deutsch', info[:description]
    schedule(events: [talk(description: { fr: 'Français' })])
    assert_equal 'Français', info[:description]
    schedule(events: [talk(description: { de: nil })])
    assert_nil info[:description]
    schedule(events: [talk(abstract: 'Abstract', description: 'Text')])
    assert_equal 'Abstract', info[:description]
  end

  test 'sets the language only if there is no doubt' do
    schedule
    assert_equal 'deu', import.original_language
    [%w[de en], [], ['xx']].each do |languages|
      schedule(events: [talk(languages: languages)])
      refute info.key?(:original_language), languages.inspect
    end
  end

  test 'keeps the id of an earlier schedule, and updates the link' do
    schedule
    assert_equal '42', import.remote_id
    assert_equal 'https://hub.example/event/talk/', @event.link
    schedule(events: [talk(url: nil)])
    assert_equal 'https://hub.example/event/talk/', import.link
  end

  test 'imports links and attachments' do
    schedule(events: [talk(
      links: [
        { type: 'FEEDBACK', url: '/feedback', title: 'Feedback' },
        { type: 'INTERPRETATION', url: 'https://hub.example/x', title: 'x' },
        { type: 'ACTIVITYPUB', url: 'https://social.example/@talk', title: 'Discussion' },
        { type: 'WEB', url: '/hub/page', title: '' },
        { type: 'WEB', url: 'javascript:alert(1)', title: 'bad' }
      ],
      attachments: [{ url: 'https://files.example/a.pdf', title: 'Vortragsfolien' }, { url: 'https://files.example/b.zip', title: 'Code' }]
    )])
    import
    assert_equal [%w[SLIDES https://files.example/a.pdf], %w[RELATED https://files.example/b.zip],
                  %w[ACTIVITYPUB https://social.example/@talk], %w[WEB https://hub.example/hub/page]],
                 @event.links.order(:order).pluck(:link_type, :url)

    @event.links.first.update!(name: 'edited')
    assert_no_difference('Link.count') { import }
    assert_equal 'edited', @event.links.first.name
  end

  test 'imports the links of people' do
    schedule(persons: [person(ALICE, links: [{ type: 'ACTIVITYPUB', url: 'https://social.example/@alice', title: 'Fediverse' }])])
    import
    assert_equal ['https://social.example/@alice'], Person.sole.links.pluck(:url)
  end

  test 'people with the same name stay separate' do
    existing = create_person('Alice', OTHER_ALICE)
    schedule
    import
    refute_includes @event.participations.map(&:person), existing
    assert_equal 2, Person.where(name: 'Alice').count
    assert_no_difference('Person.count') { import }
  end

  test 'the preview predicts what the import does' do
    create_person('Alice', OTHER_ALICE)
    schedule
    preview = ScheduleImportPreview.new(@conference).run
    assert_equal [[:create, 1]], preview[:person_changes].map { |change| [change.status, change.namesakes] }
    import
    assert_equal [[:update, 0]], ScheduleImportPreview.new(@conference).run[:person_changes].map { |change| [change.status, change.namesakes] }
  end

  test 'warns about published events which should not be recorded' do
    schedule(events: [talk(flags: ['DO_NOT_RECORD'])])
    assert_equal [@event], ScheduleImportPreview.new(@conference).run[:do_not_record]
    @event.update!(release_date: nil)
    assert_empty ScheduleImportPreview.new(@conference).run[:do_not_record]
  end

  test 'numeric ids only count for the installation they come from' do
    frab = { schedule: { conference: { days: [{ rooms: { Hall: [{ guid: 'event-1', id: 1, title: 'Talk', slug: 'talk', persons: [{ id: 7, public_name: 'Bob' }] }] } }] } } }
    @conference.update!(schedule_xml: frab.to_json, schedule_url: 'https://frab.example/schedule.json')
    other = create_person('Somebody else', '7', source: 'schedule:other.example')
    import
    assert_equal ['Bob'], @event.participations.map { |participation| participation.person.name }
    assert_equal 'schedule:frab.example', @event.participations.sole.person.person_identifiers.sole.source
    refute_includes @event.participations.map(&:person), other
  end

  test 'merging keeps participations, links and identifiers' do
    target = create_person('Alice', OTHER_ALICE)
    target.links.create!(url: 'https://a.example/', name: 'a')
    schedule(persons: [person(ALICE, links: [{ type: 'WEB', url: 'https://a.example/', title: 'a' }, { type: 'WEB', url: 'https://b.example/', title: 'b' }])])
    import
    @event.participations.sole.person.merge_into!(target)
    assert_equal [target], @event.reload.participations.map(&:person)
    assert_equal %w[https://a.example/ https://b.example/], target.links.reload.pluck(:url).sort
    assert_equal 2, target.person_identifiers.count
  end

  test 'archives the schedule and its files' do
    schedule(events: [talk(guid: '../../evil', image: { url: 'https://files.example/i.webp' }, attachments: [{ url: 'https://files.example/x/a.pdf' }, { url: 'https://files.example/gone.pdf' }])])
    Dir.mktmpdir do |dir|
      archiver = ScheduleArchiver.new(@conference, dir)
      archiver.define_singleton_method(:download_to_file) { |url, path| url.include?('gone') ? nil : File.write(path, url) }
      result = archiver.run
      assert_equal [2, 0, 1], [result.saved, result.present, result.failed.size]
      saved = Dir.glob("#{dir}/events/**/*").select { |path| File.file?(path) }
      assert_equal %w[a.pdf i.webp], saved.map { |path| File.basename(path) }.sort
      assert_equal 2, archiver.run.present
      assert_path_exists "#{dir}/schedule.v2.json"
    end
  end

  def create_person(name, guid, source: 'schedule')
    Person.create!(name: name).tap { |created| created.person_identifiers.create!(guid: guid, source: source) }
  end
end
