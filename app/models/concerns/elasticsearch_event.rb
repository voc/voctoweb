require 'active_support/concern'

module ElasticsearchEvent
  extend ActiveSupport::Concern

  included do
    include Elasticsearch::Model
    include Elasticsearch::Model::Callbacks unless ENV['SKIP_ELASTICSEARCH']

    index_name ENV.fetch('ELASTICSEARCH_INDEX', "media-event-#{Rails.env}")

    def as_indexed_json(_options = {})
      as_json(
        only: %i[title subtitle description persons length release_date date updated_at slug original_language translations],
        methods: :remote_id,
        id: :guid,
        include: {
          conference: { only: %i[title acronym] },
          subtitles: { only: %i[language], methods: :fulltext }
        }
      )
    end
  end

  class_methods do

    def query(term, sort = nil)
      term ||= ''

      search_definition = { query: {} }
      search_definition[:query] = {
        function_score:  {
          query:  {
            bool:  {
              should:  [
                {
                  multi_match: {
                    query: term,
                    fields: [
                      'title',
                      'conference.title'
                    ],
                    type: 'phrase',
                    boost: 9000
                  }
                },
                {
                  multi_match: {
                    query: term,
                    fields: [
                      'title'
                    ],
                    operator: 'and',
                    boost: 4000
                  }
                },
                {
                  multi_match:  {
                    query:  term,
                    fields:  [
                      'title^20',
                      'subtitle^4',
                      'persons^5',
                      'slug^3',
                      'remote_id^3',
                      'conference.acronym^3',
                      'conference.title^3',
                      'description^2',
                      'subtitles.fulltext^1'
                    ],
                    type:  'best_fields',
                    operator:  'and',
                    fuzziness:  1
                  }
                }
              ]
            }
          },
          boost:  1.2,
          boost_mode: 'avg',
          functions: [
            { gauss: { date: { scale: '730d', decay: 0.5 } } }
          ]
        }
      }
        
      # only add the sort field if the parameter is given
      if sort == 'desc'
        search_definition[:sort]  = { date: { order: 'desc'} }
      elsif sort == 'asc'
        search_definition[:sort]  = { date: { order: 'asc'} }
      end

      search_for search_definition
    end

    def query_persons(term, sort)
      term ||= ''

      search_definition = { query: {} }
      search_definition[:query] = {
        function_score:  {
          query:  {
            bool:  {
              should:  [
                {
                  multi_match:  {
                    query:  term,
                    fields:  [
                      'persons^3'
                    ],
                    type:  'best_fields',
                  }
                }
              ]
            }
          },
          boost:  1.2,
          functions:  [
            { gauss:  { date: { scale: '730d', decay: 0.9 } } }
          ]
        }
      }

      # only add the sort field if the parameter is given
      if sort == 'desc'
        search_definition[:sort]  = { date: { order: 'desc'} }
      elsif sort == 'asc'
        search_definition[:sort]  = { date: { order: 'asc'} }
      end

      search_for search_definition
    end

    # avoid conflict with active admins ransack #search method
    def search_for(*args, &block)
      __elasticsearch__.search(*args, &block)
    end
  end
end
