namespace :voctoweb do
  namespace :external_videos do
    desc 'Check whether embedded videos on other hosts still exist, run daily'
    task check: :environment do
      ExternalVideoCheckWorker.enqueue_all
    end
  end
end
