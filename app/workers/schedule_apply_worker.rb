class ScheduleApplyWorker
  include Sidekiq::Worker

  # Runs the person/participation import and the selected event metadata
  # updates as one job, so Conference#schedule_importing? (which checks Sidekiq's
  # queue/workers for this job) covers the whole apply, not just one half of it.
  def perform(conference_id, event_ids = [])
    PersonImportWorker.new.perform(conference_id)
    EventUpdateWorker.new.perform(event_ids) if event_ids.any?
  end
end
