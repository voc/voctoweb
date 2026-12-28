module Frontend
  module ApplicationHelper
    require 'uri'

    MARKDOWN_ALLOWED_TAGS = %w[
      p br strong em b i u del s code pre blockquote
      ul ol li a h1 h2 h3 h4 h5 h6 hr table thead tbody tr th td
    ].freeze
    MARKDOWN_ALLOWED_ATTRIBUTES = %w[href title].freeze

    # Render a (possibly markdown formatted) description as sanitized HTML.
    # Plain text keeps its line breaks, so existing descriptions render as
    # they did with simple_format.
    def markdown_description(text)
      return ''.html_safe if text.blank?

      html = markdown_renderer.render(text)
      sanitize(html, tags: MARKDOWN_ALLOWED_TAGS, attributes: MARKDOWN_ALLOWED_ATTRIBUTES)
    end

    def markdown_renderer
      @markdown_renderer ||= Redcarpet::Markdown.new(
        Redcarpet::Render::HTML.new(hard_wrap: true, escape_html: true, safe_links_only: true),
        autolink: true,
        no_intra_emphasis: true,
        strikethrough: true,
        tables: true,
        fenced_code_blocks: true,
        lax_spacing: true
      )
    end

    def event_json_ld(event)
      # same order as the players in events/show
      if event.recordings.video.present?
        type = 'VideoObject'
        recording = event.preferred_recording
      elsif event.playable_external_videos.any?
        type = 'VideoObject'
      elsif event.relive_present?
        return
      elsif event.recordings.audio.present?
        type = 'AudioObject'
        recording = event.audio_recordings.first
      else
        return
      end

      metadata = {
        '@context' => 'https://schema.org',
        '@type' => type,
        'name' => event.title.to_s,
        'description' => event.short_description.to_s,
        'thumbnailUrl' => event.poster_url.to_s,
        'uploadDate' => event.release_date.to_s,
        'duration' => "PT#{event.duration}S",
        'recordedAt' => {
          '@type' => 'Event',
          'name' => event.conference.title.to_s
        },
        'publisher' => {
          '@type' => 'Organization',
          'name' => 'media.ccc.de',
          'logo' => {
            '@type' => 'ImageObject',
            'url' => '/apple-touch-icon.png',
            'width' => 180,
            'height' => 180
          }
        }
      }
      metadata['contentUrl'] = recording.url if recording
      metadata['embedUrl'] = oembed_event_url(slug: event.slug) if type == 'VideoObject'
      metadata['author'] = event.persons.map { |person| { 'name' => person } } if event.persons.present?

      ERB::Util.json_escape(metadata.to_json)
    end

    def event_discord_component_embed_json(event)
      url = event_url(slug: event.slug)
      # No escaping in the title because discord doesn't really parse the escaping parts in links
      # escaping results in titles looking more broken only, not less. Works fine in persons though.
      content = "## [#{event.title}](#{url})"
      content += "\n#{markdown_escape(event.persons.join(', '))}" if event.persons.present?
      content += "\n\n#{event.short_description}"

      embed = {
        'component' => {
          'type' => 17,
          'components' => [
            {
              'type' => 9,
              'components' => [
                {
                  'type' => 10,
                  'content' => content
                }
              ],
              'accessory' => {
                'type' => 11,
                'media' => {
                  'url' => (event.poster_url || event.thumb_url).to_s
                },
                'description' => "Preview image for #{event.title}"
              }
            },
            {
              'type' => 1,
              'components' => [
                {
                  'type' => 2,
                  'style' => 5,
                  'label' => 'Watch on media.ccc.de',
                  'url' => url
                }
              ]
            }
          ]
        }
      }

      ERB::Util.json_escape(embed.to_json)
    end

    def markdown_escape(text)
      text.to_s.gsub(/[\\`*_~|\[\]<>#]/) { |char| "\\#{char}" }
    end

    def oembed_api_event_url(event)
      (public_oembed_url(url: event_url(slug: event.slug))).freeze
    end

    def facebook_url(title, url)
      'https://www.facebook.com/sharer/sharer.php?t='.freeze + URI.encode_www_form_component(title) + '&u=' + URI.encode_www_form_component(url)
    end

    def diaspora_url(title, url)
      'https://share.diasporafoundation.org/?title='.freeze + URI.encode_www_form_component(title).gsub(/\+/, '%20') + '&url=' + URI.encode_www_form_component(url)
    end

    def mail_url(title, url)
      content = ERB::Util.url_encode(title + ': ' + url)
      subject = ERB::Util.url_encode(title)
      URI::MailTo.build(['', [['subject', subject], ['body', content]]]).to_s.freeze
    end

    def breadcrumbs_trail
      path = if @conference
               @conference.slug
             elsif @folders
               @folders.last.parent_path
             else
               ''.freeze
             end
      parts = path.split('/')
      return if parts.blank?

      if @playlist
        parts += ['playlist']
      elsif @event
        parts += ['event']
      elsif @tag
        parts += [@tag]
      end
      current = parts.pop
      yield parts.map!(&:freeze), current.freeze
    end

    def keywords
      if @event&.tags
        [@event.tags, I18n.t('custom.header.keywords')].join(', ')
      else
        I18n.t('custom.header.keywords')
      end
    end

    def duration_in_minutes(duration)
      "#{duration / 60} min" if duration.positive?
    end

    def video_for_flash(recordings)
      url = recordings.find { |recording| recording.mime_type == 'video/mp4' }.try(:url)
      if url.present?
        h(url)
      elsif recordings.present?
        h(recordings.first.url)
      else
        # :(
        ''
      end
    end

    def persons_icon(persons)
      if persons.length <= 1
        'icon-user-light'.freeze
      else
        'icon-users-light'.freeze
      end
    end

    def display_release_date_title(event)
      return 'event and release date' if event.released_on_event_day?
      return 'event date' if event.date

      'video release date'
    end

    def relive_data(event, width, height)
      data = { width: width, height: height, m3u8: event.relive['playlist'] }
      return data unless event.relive['sprites']

      data.merge!(
        sprites: event.relive['sprites']['url'],
        'sprites-n': event.relive['sprites']['n'],
        'sprites-cols': event.relive['sprites']['cols'],
        'sprites-interval': event.relive['sprites']['interval']
      )
    end

    def external_video_notice(video)
      recipients = ['that host', video.host_settings.data_recipients.presence].compact.join(' and ')
      "Playing it sends your IP address to #{recipients}."
    end

    def external_video_data(video, event)
      {
        provider: video.provider,
        host: video.host,
        embeddable: video.embeddable?.to_s,
        embed_url: video.embed_url,
        files: video.playable_files.to_json,
        title: event.title
      }
    end

    def video_player_ivars(args = {})
      {
        height: '100%',
        width: '100%',
        event: @event
      }.merge(args)
    end

    def stretching
      'responsive'
    end
  end
end
