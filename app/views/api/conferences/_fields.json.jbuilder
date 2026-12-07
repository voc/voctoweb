json.extract! conference, :id, :acronym, :title, :slug, :schedule_url, :aspect_ratio, :recordings_path, :images_path, :logo,
              :conference_type, :starts_at, :ends_at, :languages, :parent_id, :parent_acronym, :organizer_ids, :organizer_slugs
json.images conference.images
