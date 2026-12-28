ActiveAdmin.register ExternalVideo do
  menu parent: 'Misc'

  filter :provider, as: :select, collection: ExternalVideo::PROVIDERS
  filter :url
  filter :failed_checks
  filter :updated_at

  controller do
    def scoped_collection
      super.includes(:event)
    end
  end

  index do
    selectable_column
    column :event
    column :provider
    column(:url) { |video| link_to video.url, video.url, rel: 'noreferrer' }
    column :position
    column(:available) { |video| status_tag video.available? }
    column :checked_at
    actions
  end

  show do |video|
    attributes_table do
      row :event
      row :provider
      row(:url) { link_to video.url, video.url, rel: 'noreferrer' }
      row :embed_url
      row(:embeddable) { status_tag video.embeddable? }
      row(:files) { pre video.files_raw }
      row :remote_id
      row :language
      row :duration
      row :license
      row :position
      row(:available) { status_tag video.available? }
      row :checked_at
      row(:preview) { image_tag video.preview_url, width: 320 if video.preview_url }
    end
  end

  form do |f|
    f.inputs 'External Video', 'Embedded after the visitor agreed, never copied to our CDN' do
      f.input :event_id, as: :number, label: 'Event ID'
      f.input :provider, as: :select, collection: ExternalVideo::PROVIDERS, include_blank: false
      f.input :url, hint: 'e.g. https://peertube.example/w/<id>, or the main file'
      f.input :embed_url, hint: 'derived from the URL for PeerTube'
      f.input :files_raw, as: :text, label: 'Files', hint: 'provider "file" only: [{"url": …, "mime_type": "video/mp4", "label": …}]'
      f.input :language, as: :select, collection: Languages.all
      f.input :duration, hint: 'in seconds'
      f.input :license
      f.input :position, hint: 'the lowest number is shown first, others are offered as alternative'
    end
    f.actions
  end

  member_action :check, method: :post do
    ExternalVideoCheckWorker.perform_async(resource.id)
    redirect_to resource_path, notice: 'Check queued'
  end

  action_item(:check, only: :show) do
    link_to 'Check availability', check_admin_external_video_path(resource), method: :post
  end

  permit_params :event_id, :provider, :url, :embed_url, :files_raw, :language, :duration, :license, :position
end
