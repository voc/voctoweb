class ScheduleVideoImportWorker
  include Sidekiq::Worker

  def perform(conference_id)
    conference = Conference.find(conference_id)
    result = ScheduleVideoImport.new(conference).run
    logger.info "imported #{result.imported} videos linked in the schedule of #{conference.acronym}"
    result.errors.each { |error| logger.warn error }
  end
end
