# frozen_string_literal: true

# Sidekiq client middleware which runs jobs at once in the calling process
# instead of queueing them, for instances without Redis and Sidekiq (SKIP_REDIS).
class InlineJobs
  def call(job_class, job, _queue, _redis_pool)
    job_class = job_class.constantize if job_class.is_a?(String)
    # through JSON like in the queue, so jobs get the same arguments
    job_class.new.perform(*JSON.parse(job['args'].to_json))
    false # Sidekiq does not queue the job then
  rescue StandardError => e
    # a failing job must not break the request, as it would not with a queue
    Rails.logger.error("#{job['class']} failed: #{e.class}: #{e.message}")
    false
  end
end
