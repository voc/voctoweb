# Only removes the event from other events' related lists, without refilling them.
# The lists stay shorter until the next voctoweb:related:update; recalculating just
# the affected events is possible, but likely needs a full scan of recording_views.
class RemoveFromRelatedWorker
  include Sidekiq::Worker

  def perform(event_id)
    Event.find(event_id).delete_related_from_other_events(event_id.to_s)
  end
end
