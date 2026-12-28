# Our own copy of the preview image, shown before the visitor agreed to contact the host
class ExternalVideoPreview < ApplicationRecord
  CONTENT_TYPES = %w[image/jpeg image/png image/webp].freeze
  MAX_SIZE = 2.megabytes

  belongs_to :external_video

  validates :content_type, inclusion: { in: CONTENT_TYPES }
  validates :data, length: { in: 1..MAX_SIZE }
end
