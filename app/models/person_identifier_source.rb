# frozen_string_literal: true

# UUIDs identify a person everywhere. Schedules without them, e.g. from frab, only
# have ids like "42", which belong to somebody else in the next installation.
class PersonIdentifierSource
  GLOBAL = 'schedule'
  UUID = /\A\h{8}-\h{4}-\h{4}-\h{4}-\h{12}\z/

  def initialize(conference)
    @conference = conference
  end

  def for(guid)
    guid.to_s.match?(UUID) ? GLOBAL : local
  end

  private

  def local
    @local ||= "#{GLOBAL}:#{host || @conference.acronym}"
  end

  def host
    URI.parse(@conference.schedule_url.to_s).host
  rescue URI::InvalidURIError
    nil
  end
end
