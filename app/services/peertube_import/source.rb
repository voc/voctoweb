class PeertubeImport
  # A PeerTube playlist, channel, account or single video, given by its public URL.
  # Day and room are optional hints, for playlists which hold one track of a conference.
  class Source
    PAGE_SIZE = 100
    MAX_VIDEOS = 1000

    ENDPOINTS = {
      %r{\A/(?:w/p|videos/watch/playlist|video-playlists)/([\w-]+)} => 'video-playlists/%s/videos',
      %r{\A/(?:c|video-channels)/([\w.@-]+)} => 'video-channels/%s/videos',
      %r{\A/(?:a|accounts)/([\w.@-]+)} => 'accounts/%s/videos'
    }.freeze
    SINGLE_VIDEO = %r{\A/(?:w|videos/watch)/([\w-]+)}

    attr_reader :url, :day, :room

    # One source per line: URL | day | room
    def self.parse(text)
      text.to_s.lines.map(&:strip).reject(&:blank?).map do |line|
        url, day, room = line.split('|').map(&:strip)
        new(url, day: day.presence, room: room.presence)
      end
    end

    def initialize(url, day: nil, room: nil)
      @url = url
      @day = day
      @room = room
    end

    def videos
      raise Error, "#{url} is not on an enabled external video host" unless host && ExternalVideoHost.enabled?(host)

      path = URI.parse(url).path
      ENDPOINTS.each do |pattern, endpoint|
        id = path[pattern, 1]
        return list(format(endpoint, id)) if id
      end

      id = path[SINGLE_VIDEO, 1] or raise Error, "#{url} is not a playlist, channel, account or video"
      [build(ExternalHttp.get_json(api("videos/#{id}")))]
    rescue ExternalHttp::Error => e
      raise Error, e.message
    end

    private

    def host
      @host ||= ExternalVideo.host_of(url) if url.to_s.start_with?('https://')
    end

    def api(path)
      "https://#{host}/api/v1/#{path}"
    end

    def list(endpoint)
      videos = []
      0.step(MAX_VIDEOS - 1, PAGE_SIZE) do |start|
        page = ExternalHttp.get_json(api("#{endpoint}?start=#{start}&count=#{PAGE_SIZE}"))
        # playlists wrap their videos, and keep an empty entry for deleted ones
        videos.concat(page.fetch('data', []).map { |item| item.key?('video') ? item['video'] : item }.compact)
        break if start + PAGE_SIZE >= page['total'].to_i
      end
      videos.reject { |video| video['isLive'] }.map { |video| build(video) }
    end

    def build(data)
      Video.new(
        uuid: data['uuid'], url: data['url'], title: data['name'].to_s,
        description: data['description'] || data['truncatedDescription'], duration: data['duration'],
        language: Languages.from_iso_639_1(data.dig('language', 'id')), license: data.dig('licence', 'label'),
        published_at: data['originallyPublishedAt'] || data['publishedAt'],
        preview_url: preview_url(data), source: self
      )
    end

    # Large enough for the player, without fetching the full size image
    def preview_url(data)
      fitting = Array(data['thumbnails']).select { |image| image['aspectRatio'] == '16:9' && image['width'].to_i <= 1280 }
      best = fitting.max_by { |image| image['width'].to_i }
      return best['fileUrl'] if best

      path = data['previewPath'] || data['thumbnailPath']
      URI.join("https://#{host}", path).to_s if path
    end
  end
end
