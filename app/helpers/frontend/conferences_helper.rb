module Frontend
  module ConferencesHelper
    # Link to the current list of talks, with some of its options changed
    def conference_list_path(changes = {})
      options = { tag: @tag, sort: @sorting, language: @language_filter.language, track: @language_filter.track }
      conference_path(acronym: @conference.acronym, **options.merge(changes).compact)
    end

    def filter_link(label, path, active:, count: nil)
      link_to path, class: ['btn btn-sm', active ? 'btn-primary active' : 'btn-default'], 'aria-current': active || nil do
        safe_join([label, (tag.span(count, class: 'digits') if count)].compact, ' ')
      end
    end
  end
end
