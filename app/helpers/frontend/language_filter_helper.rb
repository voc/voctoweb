module Frontend
  module LanguageFilterHelper
    def language_filter_options(languages)
      languages.map { |language| [Languages.to_string(language), language] }.sort
    end

    # labels for ConferencesController::LANGUAGE_SCOPES
    def language_filter_kinds
      [
        ['original or translation', 'audio'],
        ['original only', 'original'],
        ['translation only', 'translation'],
        ['audio or subtitles', 'any']
      ]
    end
  end
end
