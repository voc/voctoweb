# frozen_string_literal: true

# Computes what a schedule import would change without persisting anything.
# Returns arrays of person_changes, participation_changes, event_changes, and of
# do_not_record: events we published although the schedule says not to record them.
class ScheduleImportPreview
  PersonChange       = Data.define(:status, :attrs, :existing, :field_changes, :namesakes)
  ParticipationChange = Data.define(:status, :event, :person_attrs)
  EventChange        = Data.define(:event, :field_changes)

  EVENT_FIELDS   = %i[title description subtitle slug persons original_language].freeze
  PERSON_FIELDS  = %i[public_name avatar_url description].freeze

  def initialize(conference)
    @conference = conference
  end

  def run
    parser = @conference.schedule_parser
    {
      person_changes:        person_changes(parser),
      participation_changes: participation_changes(parser),
      event_changes:         event_changes(parser),
      do_not_record:         do_not_record(parser)
    }
  end

  private

  def do_not_record(parser)
    return [] unless parser.respond_to?(:do_not_record_guids)

    @conference.events.where(guid: parser.do_not_record_guids).select do |event|
      event.release_date.present? || event.recordings.any? || event.relive_present?
    end
  end

  # ── Persons ───────────────────────────────────────────────────────────────

  def person_changes(parser)
    return [] unless parser.respond_to?(:persons_by_event_guid)

    existing_people = load_existing_people(unique_person_attrs(parser))
    names = Person.where(name: unique_person_attrs(parser).pluck(:name)).group(:name).count

    unique_person_attrs(parser).map do |attrs|
      existing = find_existing(existing_people, attrs)
      if existing.nil?
        PersonChange.new(status: :create, attrs: attrs, existing: nil, field_changes: {}, namesakes: names.fetch(attrs[:name], 0))
      else
        changes = PERSON_FIELDS.each_with_object({}) do |field, h|
          new_val = attrs[field].presence
          next unless new_val
          old_val = existing.public_send(field)
          next if old_val.present? && existing.managed?

          h[field] = [old_val, new_val] unless old_val.to_s == new_val.to_s
        end
        PersonChange.new(status: :update, attrs: attrs, existing: existing, field_changes: changes, namesakes: 0)
      end
    end
  end

  # ── Participations ────────────────────────────────────────────────────────

  def participation_changes(parser)
    return [] unless parser.respond_to?(:persons_by_event_guid)

    events_by_guid = load_conference_events(parser.persons_by_event_guid.keys)
    existing_people = load_existing_people(unique_person_attrs(parser))

    existing_pairs = Participation.joins(:event)
                                  .where(events: { conference_id: @conference.id })
                                  .pluck(:event_id, :person_id).to_set

    parser.persons_by_event_guid.flat_map do |event_guid, persons|
      event = events_by_guid[event_guid]
      next [] unless event

      persons.filter_map do |attrs|
        person = find_existing(existing_people, attrs)
        next if person && existing_pairs.include?([event.id, person.id])

        ParticipationChange.new(
          status:      person ? :new : :new_with_person,
          event:       event,
          person_attrs: attrs
        )
      end
    end
  end

  # ── Event metadata ────────────────────────────────────────────────────────

  def event_changes(parser)
    info_by_guid   = parser.event_info_by_guid
    events_by_guid = load_conference_events(info_by_guid.keys)

    info_by_guid.filter_map do |guid, info|
      event = events_by_guid[guid]
      next unless event

      changes = EVENT_FIELDS.each_with_object({}) do |field, h|
        next unless info.key?(field)

        old_val = event.public_send(field)
        new_val = info[field]
        h[field] = [old_val, new_val] unless old_val.to_s == new_val.to_s
      end
      EventChange.new(event: event, field_changes: changes) if changes.any?
    end
  end

  # ── Helpers ───────────────────────────────────────────────────────────────

  def unique_person_attrs(parser)
    return [] unless parser.respond_to?(:persons_by_event_guid)

    @unique_person_attrs ||= begin
      seen = Set.new
      parser.persons_by_event_guid.values.flatten.select do |attrs|
        key = attrs[:guid] || attrs[:name]
        seen.add?(key)
      end
    end
  end

  # same rules as PersonImportWorker#find_person
  def find_existing(people, attrs)
    by_guid, by_name = people
    attrs[:guid].present? ? by_guid[attrs[:guid]] : by_name[attrs[:name]]
  end

  def load_existing_people(attrs_list)
    sources = PersonIdentifierSource.new(@conference)
    with_guid, without_guid = attrs_list.partition { |attrs| attrs[:guid].present? }

    by_guid = PersonIdentifier.where(guid: with_guid.pluck(:guid)).includes(:person)
                              .select { |identifier| identifier.source == sources.for(identifier.guid) }
                              .to_h { |identifier| [identifier.guid, identifier.person] }
    by_name = Person.where(name: without_guid.pluck(:name)).index_by(&:name)

    [by_guid, by_name]
  end

  def load_conference_events(guids)
    Event.where(guid: guids, conference_id: @conference.id).index_by(&:guid)
  end
end
