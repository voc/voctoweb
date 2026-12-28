module FahrplanUpdater
  extend ActiveSupport::Concern

  def fill_event_info
    return unless conference.downloaded?

    info = conference.schedule_parser.event_info_by_guid[guid]
    return if info.blank?

    update_event_info(info)
  end

  # update event attributes from schedule XML
  def update_event_info(info)
    self.title = info.delete(:title)
    # schedule2 has no numeric ids, keep the one we got from an earlier schedule
    id = info.delete(:id)
    self.metadata = (metadata || {}).merge('remote_id' => id) if id.present?
    # fallback to link schedule url based link generation, when not set in fahrplan
    self.link = info.delete(:link).presence || get_event_url(id) || link
    update info
  end

  private

  def get_event_url(id)
    return unless id.present? && conference.schedule_url&.end_with?('schedule.xml')

    conference.schedule_url.sub('schedule.xml', "events/#{id}.html").freeze
  end
end
