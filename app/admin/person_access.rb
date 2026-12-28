ActiveAdmin.register PersonAccess do
  menu parent: 'Misc'
  actions :index, :show, :destroy
  includes :person, user: :identities

  scope :pending, default: true
  scope :granted
  scope :rejected
  scope :all

  filter :created_at

  index do
    column(:user) { |access| link_to access.user.display_name, admin_user_path(access.user) }
    column(:identities) { |access| access.user.identities.map(&:uid).join(', ') }
    column(:person) { |access| link_to access.person.name, admin_person_path(access.person) }
    column :message
    column(:state) { |access| status_tag access.state }
    column :granted_via
    column :created_at
    actions defaults: true do |access|
      unless access.granted?
        item 'Grant', grant_admin_person_access_path(access), method: :post, class: 'member_link',
                      data: { confirm: "Let #{access.user.display_name} manage #{access.person.name}?" }
      end
      item 'Reject', reject_admin_person_access_path(access), method: :post, class: 'member_link' unless access.rejected?
    end
  end

  member_action :grant, method: :post do
    resource.grant!('admin')
    redirect_back_or_to admin_person_accesses_path, notice: "#{resource.user.display_name} can manage #{resource.person.name} now"
  end

  member_action :reject, method: :post do
    resource.rejected!
    redirect_back_or_to admin_person_accesses_path, notice: 'Rejected'
  end
end
