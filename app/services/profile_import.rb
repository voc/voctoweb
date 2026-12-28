# frozen_string_literal: true

# Takes over a profile exported from the hub (hub-public-profile). The export is
# not signed: it transfers data, but proves nothing about who somebody is.
class ProfileImport
  class Error < StandardError; end

  FORMAT = 'hub-public-profile'
  VERSION = 1
  MAX_SIZE = 10.megabytes # it may contain an image

  def initialize(json)
    raise Error, 'The file is too large' if json.bytesize > MAX_SIZE

    @data = JSON.parse(json)
    raise Error, 'This is not a profile exported from the hub' unless @data.is_a?(Hash) && @data['format'] == FORMAT
    raise Error, 'This version of the export is not supported' unless @data['version'] == VERSION
  rescue JSON::ParserError, EncodingError
    raise Error, 'This is not a profile exported from the hub'
  end

  # Empty fields of the export do not overwrite anything, and links are only added
  def apply(person)
    person.transaction do
      person.update!({ public_name: @data['name'], description: @data['biography'] }.transform_values(&:to_s).compact_blank)
      Array(@data['links']).grep(Hash).each do |link|
        type = Link::PERSON_LINK_TYPES.include?(link['type']) ? link['type'] : 'RELATED'
        url = link['link'].to_s
        person.links.find_or_create_by!(url: url) { |new| new.assign_attributes(name: link['name'].presence || url, link_type: type) }
      end
    end
  rescue ActiveRecord::RecordInvalid => e
    raise Error, e.message
  end
end
