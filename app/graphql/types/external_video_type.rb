module Types
  class ExternalVideoType < Types::BaseObject
    description 'A video which is hosted somewhere else. Ask for consent before loading embedUrl or files, both contact a third party.'

    class FileType < Types::BaseObject
      graphql_name 'ExternalVideoFile'

      field :url, UrlType, null: false, hash_key: 'url'
      field :mime_type, String, null: false, hash_key: 'mime_type'
      field :label, String, null: true, hash_key: 'label'
    end

    field :provider, String, 'Either `peertube` or `file`', null: false
    field :host, String, 'The host to name when asking for consent', null: false
    field :url, UrlType, 'The original page, or file, to link to', null: false
    field :embed_url, UrlType, 'Player page for an iframe', null: true
    field :files, [FileType], 'Video and subtitle files, if the provider has no player page', null: false
    field :preview_url, UrlType, 'Preview image, served by us', null: true
    field :language, String, 'encoded as ISO 639-2', null: true
    field :duration, Integer, 'duration in seconds', null: true
    field :license, String, null: true

    def preview_url
      object.preview_url && "#{Settings.frontend_url}#{object.preview_url}"
    end
  end
end
