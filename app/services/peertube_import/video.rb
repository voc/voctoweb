class PeertubeImport
  Video = Struct.new(:uuid, :url, :title, :description, :duration, :language, :license, :published_at,
                     :preview_url, :source, keyword_init: true) do
    # Federated videos are embedded from the instance they were uploaded to
    def host
      ExternalVideo.host_of(url)
    end

    # identifies the video in the admin form
    def key
      "#{host}/#{uuid}"
    end

    # An event for videos without any schedule. The guid is derived from the
    # video, importing it again finds the same event.
    def to_schedule_entry
      ScheduleEntry.new(
        guid: Digest::UUID.uuid_v5(Digest::UUID::URL_NAMESPACE, url), title: title, description: description,
        persons: [], date: published_at, day: published_at.to_s.first(10), duration: duration, language: language, links: []
      )
    end
  end
end
