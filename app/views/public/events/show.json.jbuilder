json.cache! json_cached_key(:event, @event, @event.recordings, @event.external_videos), race_condition_ttl: 30 do
  json.partial! 'public/shared/event', event: @event
  json.recordings @event.recordings, partial: 'public/shared/recording', as: :recording
  json.external_videos @event.external_videos.select(&:available?), partial: 'public/shared/external_video', as: :external_video
end
