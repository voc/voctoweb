namespace :voctoweb do
  namespace :events do
    desc 'Update audio and subtitle languages of all events from their recordings'
    task update_languages: :environment do
      updated = 0
      Event.includes(:recordings).find_each do |event|
        updated += 1 if event.update_languages!(event.recordings)
      end
      puts "Updated languages of #{updated} events"
    end
  end
end
