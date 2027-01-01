# Without Redis there is no queue, jobs run within the request instead.
if ENV['SKIP_REDIS']
  Rails.application.config.to_prepare do
    Sidekiq.configure_client do |config|
      config.client_middleware { |chain| chain.add InlineJobs }
    end
  end
end
