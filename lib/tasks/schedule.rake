namespace :voctoweb do
  namespace :schedule do
    desc 'Save the schedule of a conference with all attachments and images'
    task :archive, %i[acronym directory] => :environment do |_, args|
      conference = Conference.find_by!(acronym: args.fetch(:acronym))
      result = ScheduleArchiver.new(conference, args.fetch(:directory)).run
      puts "#{result.saved} files saved, #{result.present} already there, #{result.failed.size} failed"
      result.failed.each { |url, error| puts "  #{url}: #{error}" }
      exit 1 if result.failed.any?
    end
  end
end
