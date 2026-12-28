# frozen_string_literal: true

class PersonImportWorker
  include Sidekiq::Worker

  def perform(conference_id)
    conference = Conference.find(conference_id)
    return unless conference.downloaded?

    parser = conference.schedule_parser
    return unless parser.respond_to?(:persons_by_event_guid)

    info_by_guid     = parser.event_info_by_guid
    persons_by_event = parser.persons_by_event_guid
    links_by_event   = parser.respond_to?(:links_by_event_guid) ? parser.links_by_event_guid : {}
    @identifier_sources = PersonIdentifierSource.new(conference)
    store_schedule   = Event.column_names.include?('schedule')

    ActiveRecord::Base.transaction do
      conference.events.each do |event|
        if store_schedule && (info = info_by_guid[event.guid])
          event.update_column(:schedule, info)
        end

        (persons_by_event[event.guid] || []).each_with_index do |attrs, index|
          person = upsert_person(attrs)
          participation = Participation.find_or_initialize_by(event: event, person: person)
          participation.role  = attrs[:role] if attrs[:role]
          participation.order = index
          participation.url   = attrs[:url].presence
          participation.save!
        end
        import_links(event, links_by_event[event.guid])
      end
    end
  end

  private

  def upsert_person(attrs)
    person = find_person(attrs) || Person.new(name: attrs[:name])

    updates = attrs.slice(:public_name, :avatar_url, :description).compact_blank
    updates = updates.select { |field, _| person[field].blank? } if person.managed?
    person.assign_attributes(updates)
    person.save!

    ensure_identifier(person, attrs[:guid])
    import_links(person, attrs[:links])
    person
  end

  # Names are not unique. Whoever has an identifier is only found by it, people
  # with the same name are suggested for merging in the admin backend.
  def find_person(attrs)
    return Person.find_by(name: attrs[:name]) if attrs[:guid].blank?

    PersonIdentifier.find_by(guid: attrs[:guid], source: @identifier_sources.for(attrs[:guid]))&.person
  end

  # Only adds links, somebody might have edited the existing ones
  def import_links(linkable, links)
    links&.each do |attrs|
      linkable.links.find_or_create_by!(url: attrs[:url]) { |link| link.assign_attributes(attrs) }
    end
  end

  def ensure_identifier(person, guid)
    return if guid.blank?

    PersonIdentifier.find_or_create_by!(guid: guid, source: @identifier_sources.for(guid)) do |pi|
      pi.person = person
    end
  end
end
