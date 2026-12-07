json.array!(@organisations) do |organisation|
  json.partial! 'fields', organisation: organisation
  json.api_url api_organisation_url(organisation, format: :json)
end
