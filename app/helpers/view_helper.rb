module ViewHelper
  def show_recording_url(recording)
    "(#{recording.get_recording_url})"
  end

  def show_folder(label: 'Path', path: '/')
    return nil if label.empty?

    "#{label} (#{path})"
  end

  def show_event_folder(event, filename)
    label = event.send(filename)
    path = File.join(event.conference.get_images_url, label)
    show_folder label: label, path: path
  end

  def show_recording_path(recording)
    show_folder label: recording.filename, path: recording.get_recording_url
  end

  # Renders old → new as one line: unchanged prefix/suffix in context, with only
  # the actually-changed words struck through (old) / highlighted (new) in between.
  def inline_word_diff(old_val, new_val, context: 40)
    old_str = old_val.to_s
    new_str = new_val.to_s
    return content_tag(:span, new_str.presence || '(empty)', style: 'color:#1a7a1a') if old_str.blank?
    return content_tag(:span, old_str, style: 'color:#932419;text-decoration:line-through') if new_str.blank?
    return content_tag(:span, old_str) if old_str == new_str

    old_words = old_str.split(/(\s+)/)
    new_words = new_str.split(/(\s+)/)

    prefix_len = common_length(old_words, new_words)
    suffix_len = common_length(old_words.reverse, new_words.reverse, limit: [old_words.size, new_words.size].min - prefix_len)

    prefix  = old_words[0...prefix_len].join
    old_mid = old_words[prefix_len...(old_words.size - suffix_len)].join
    new_mid = new_words[prefix_len...(new_words.size - suffix_len)].join
    suffix  = old_words[(old_words.size - suffix_len)..].join

    safe_join([
      (prefix.length > context ? "…#{prefix[-context..]}" : prefix),
      (content_tag(:del, old_mid, style: 'color:#932419;background:#fdecea;text-decoration:line-through;padding:0 2px') if old_mid.present?),
      (content_tag(:ins, new_mid, style: 'color:#1a7a1a;background:#eaf6ea;text-decoration:none;font-weight:600;padding:0 2px') if new_mid.present?),
      (suffix.length > context ? "#{suffix[0...context]}…" : suffix)
    ].compact)
  end

  private

  def common_length(a, b, limit: [a.size, b.size].min)
    n = 0
    n += 1 while n < limit && a[n] == b[n]
    n
  end
end
