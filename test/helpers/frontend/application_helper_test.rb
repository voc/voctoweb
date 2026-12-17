require 'test_helper'

module Frontend
  class ApplicationHelperTest < ActionView::TestCase
    include Frontend::ApplicationHelper

    test 'markdown_description returns empty string for blank input' do
      assert_equal '', markdown_description(nil)
      assert_equal '', markdown_description('')
    end

    test 'markdown_description renders emphasis, links and lists' do
      html = markdown_description(<<~MD)
        Wir vom [Podcast](https://example.org/podcast) erklären **Live-Podcasting**.

        1. erste Frage
        1. zweite Frage
      MD

      assert_includes html, '<a href="https://example.org/podcast">Podcast</a>'
      assert_includes html, '<strong>Live-Podcasting</strong>'
      assert_includes html, '<ol>'
      assert_includes html, '<li>erste Frage</li>'
    end

    test 'markdown_description keeps single line breaks of plain text' do
      html = markdown_description("line one\nline two\n\nsecond paragraph")

      assert_includes html, "line one<br>\nline two"
      assert_includes html, '<p>second paragraph</p>'
    end

    test 'markdown_description autolinks bare urls' do
      assert_includes markdown_description('see https://media.ccc.de'), '<a href="https://media.ccc.de">'
    end

    test 'markdown_description renders github flavored tables and strikethrough' do
      html = markdown_description(<<~MD)
        ~~old~~ new

        | Talk | Room |
        | ---- | ---- |
        | Opening | Saal 1 |
      MD

      assert_includes html, '<del>old</del>'
      assert_includes html, '<th>Talk</th>'
      assert_includes html, '<td>Saal 1</td>'
    end

    test 'markdown_description escapes raw html and removes unsafe links' do
      html = markdown_description(<<~MD)
        <script>alert(1)</script>
        [click](javascript:alert(1))
        <img src=x onerror="alert(1)">
      MD

      assert_not_includes html, '<script'
      assert_not_includes html, 'javascript:'
      assert_includes html, '&lt;img'
      assert_not_includes html, '<img'
      assert html.html_safe?
    end
  end
end
