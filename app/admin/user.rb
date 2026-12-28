ActiveAdmin.register User do
  menu parent: 'Misc'
  actions :index, :show, :destroy

  filter :name
  filter :last_login_at

  index do
    column(:name, &:display_name)
    column(:identities) { |user| user.identities.map(&:uid).join(', ') }
    column(:people) { |user| user.people.map(&:name).join(', ') }
    column :last_login_at
    actions
  end

  show title: :display_name do |user|
    attributes_table do
      row :name
      row(:identities) { user.identities.map { |identity| "#{identity.provider}: #{identity.uid}" }.join(', ') }
      row :last_login_at
      row :created_at
    end
    table_for user.person_accesses.includes(:person) do
      column(:person) { |access| link_to access.person.name, admin_person_path(access.person) }
      column(:state) { |access| status_tag access.state }
      column :granted_via
    end
  end
end
