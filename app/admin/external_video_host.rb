ActiveAdmin.register ExternalVideoHost do
  menu parent: 'Misc'

  filter :host
  filter :enabled

  index do
    selectable_column
    column :host
    column :enabled
    column :privacy_url
    column :data_recipients
    actions
  end

  form do |f|
    f.inputs 'External Video Host', 'Videos are only embedded from hosts listed here, others are linked' do
      f.input :host, hint: 'e.g. peertube.example'
      f.input :enabled
      f.input :privacy_url, hint: 'privacy policy, linked next to the video'
      f.input :data_recipients, hint: 'others who get the visitor\'s IP address, e.g. "cdn.example.com" or "mirrors"'
    end
    f.actions
  end

  permit_params :host, :enabled, :privacy_url, :data_recipients
end
