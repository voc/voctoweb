json.extract! external_video, :provider, :host, :url, :embed_url, :files, :language, :duration, :license, :updated_at
json.preview_url external_video.preview_url && "#{Settings.frontend_url}#{external_video.preview_url}"
