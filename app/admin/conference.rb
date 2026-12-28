ActiveAdmin.register Conference do
  filter :acronym
  filter :title
  filter :conference_type
  filter :starts_at
  filter :ends_at
  filter :slug, label: 'UI Path'
  filter :recordings_path
  filter :images_path
  filter :updated_at

  index do
    selectable_column
    column :acronym
    column :conference_type
    column :starts_at
    column :ends_at
    column 'UI Path', :slug
    column :recordings_path
    column :images_path
    column :schedule_url
    column :created_at do |conference|
      l(conference.created_at, format: :pretty_datetime)
    end
    actions
  end

  show do |c|
    attributes_table do
      row :acronym
      row :title
      row :conference_type
      row :parent
      row :starts_at
      row :ends_at
      row :languages do |c|
        c.languages.join(', ')
      end
      row('Colors') { |c| c.metadata&.slice('colors') }
      row :organizers do |c|
        c.organizers.map { |o| link_to o.name, [:admin, o] }.join(', ').html_safe
      end
      row :recordings_path do
        div show_folder label: c.recordings_path, path: c.get_recordings_url
      end
      row :images_path do
        div show_folder label: c.images_path, path: c.get_images_url
      end
      row('UI Path') { |conference| conference.slug }
      row :logo
      row :description
      row :link
      row :global_event_notes
      row :aspect_ratio
      row :schedule_url
      row :schedule_xml do
        div c.schedule_xml.try(:truncate, 200)
      end
      row :schedule_state
      row :created_at
      row :updated_at
      row :metadata do
        div c.metadata.try(:truncate, 200)
      end
      row :custom_css do
        div c.custom_css.try(:truncate, 200)
      end
    end
    table_for c.events.order('slug ASC') do
      column "Events" do |event|
        link_to "#{event.slug} (#{event.title})", [ :admin, event ]
      end
    end
  end

  form do |f|
    f.inputs "Conference Details" do
      f.input :acronym
      f.input :title
      f.input :conference_type, as: :select, collection: Conference::TYPES.keys
      f.input :parent, collection: Conference.where.not(id: f.object.id).order(:acronym).pluck(:acronym, :id)
      f.input :starts_at, as: :datetime_picker
      f.input :ends_at, as: :datetime_picker
      f.input :languages, as: :check_boxes, collection: Settings.languages, label: 'Languages'
      f.input :organizers, as: :check_boxes, collection: Organisation.order(:name)
      f.input :schedule_url
      f.input :aspect_ratio, collection: Conference::ASPECT_RATIO
      f.input :slug, label: 'UI Path'
      f.input :description #, input_html: { class: 'tinymce' }
      f.input :link
      f.input :global_event_notes, hint: 'Notes to be shown as a notice on the page of every lecture in this conference'
    end
    f.inputs "Paths" do
      f.input :recordings_path, hint: conference.get_recordings_url
      f.input :images_path, hint: conference.get_images_url
    end
    f.inputs "Files" do
      f.input :logo, hint: 'filename in images path'
      f.input :logo_does_not_contain_title, :as => :boolean, hint: 'displays title below conference logo in player view'
    end
    f.inputs "Meta" do
      f.input :subtitles, :as => :boolean, label: 'Conference has subtitles', hint: 'displays subtitle appeal below player'
      f.input :custom_css
    end
    f.actions
  end

  member_action :download_schedule, method: :post do
    conference = Conference.find(params[:id])
    unless conference.schedule_url.empty?
      conference.url_changed!
    end
    redirect_to action: :show
  end

  member_action :duplicate, method: :post do
    original = Conference.find(params[:id])
    copy = original.dup

    current_year = Time.current.year.to_s
    previous_year = (Time.current.year - 1).to_s

    if original.acronym&.include?(previous_year) or original.recordings_path&.include?(previous_year)

      %i[slug title link recordings_path images_path schedule_url acronym].each do |field|
        value = original.public_send(field)
        next if value.blank?

        copy.public_send("#{field}=", value.gsub(previous_year, current_year))
      end

      if not original.acronym&.include?(previous_year) and original.acronym&.match?(/\d+/)
        num = original.acronym[/\d+/].to_i
        copy.acronym = original.acronym.gsub(num.to_s, (num + 1).to_s)

        if not original.title&.include?(previous_year) and original.title&.include?(num.to_s)
          copy.title = original.title.gsub(num.to_s, (num + 1).to_s)
        end
      end

    else
      copy.acronym = "duplicate-of-#{original.slug}"
      copy.title = "Duplicate of #{original.title}"
      copy.slug = "#{original.slug}+1"
    end
    if copy.save
      redirect_to edit_admin_conference_path(copy), notice: 'Conference duplicated successfully.'
    else
      redirect_to admin_conference_path(original), alert: "Failed to duplicate conference as #{copy.acronym}."
    end
  end

  member_action :peertube_import, method: %i[get post] do
    @conference = resource
    @sources = params[:sources] || resource.metadata&.fetch('peertube_sources', nil)
    @page_title = "PeerTube import for #{@conference.acronym}"
    import = PeertubeImport.new(@conference, @sources)

    if request.post?
      result = import.apply(params.fetch(:mapping, {}).permit!.to_h)
      @conference.update!(metadata: (@conference.metadata || {}).merge('peertube_sources' => @sources))
      flash[:notice] = "#{result.imported} videos imported"
      flash[:error] = result.errors.first(10).join(' / ') if result.errors.any?
      next redirect_to peertube_import_admin_conference_path(@conference)
    end

    if params[:sources].present?
      @rows = import.preview
      @entries = import.entries
    end
  rescue PeertubeImport::Error => e
    flash.now[:error] = e.message
  end

  member_action :import_schedule_videos, method: :post do
    import = ScheduleVideoImport.new(resource)
    if import.talks.any?
      ScheduleVideoImportWorker.perform_async(resource.id)
      flash[:notice] = "Importing #{import.talks.size} videos in the background"
    elsif import.missing_hosts.any?
      flash[:error] = "Enable these external video hosts first: #{import.missing_hosts.join(', ')}"
    else
      flash[:error] = 'The schedule does not link to any video files'
    end
    redirect_to action: :show
  end

  action_item(:import_schedule_videos, only: :show, if: proc { conference.downloaded? }) do
    link_to 'Import videos linked in schedule', import_schedule_videos_admin_conference_path(conference), method: :post
  end

  action_item(:peertube_import, only: :show) do
    link_to 'PeerTube import', peertube_import_admin_conference_path(conference)
  end

  action_item(:add_event, only: [:show, :edit]) do
    link_to 'View', conference_path(acronym: conference.acronym), method: :get
  end

  action_item(:download_schedule, only: :show) do
    link_to 'Download Schedule', download_schedule_admin_conference_path(conference), method: :post
  end

  action_item(:duplicate, only: [:show, :edit]) do
    link_to 'Duplicate', duplicate_admin_conference_path(conference), method: :post, data: { confirm: 'Are you sure you want to duplicate this conference?' }
  end

  action_item(:add_event, only: [:show, :edit]) do
    link_to 'Add Event', new_admin_event_path(event: {conference_id: conference.id}), method: :get
  end

  controller do
    def permitted_params
      params.permit conference: [ :acronym,
                                  :title,
                                  :description,
                                  :link,
                                  :global_event_notes,
                                  :schedule_url,
                                  :recordings_path,
                                  :images_path,
                                  :logo,
                                  :logo_does_not_contain_title,
                                  :slug,
                                  :aspect_ratio,
                                  :subtitles,
                                  :custom_css,
                                  :conference_type,
                                  :parent_id,
                                  :starts_at,
                                  :ends_at,
                                  languages: [],
                                  organizer_ids: [],
                                ]
    end
  end
end
