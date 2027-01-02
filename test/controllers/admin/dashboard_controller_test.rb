require 'test_helper'
require 'minitest/mock'

class Admin::DashboardControllerTest < ActionController::TestCase
  setup do
    @user = create :admin_user
    sign_in @user
  end

  test "should show dashboard" do
    get 'index'
    assert_response :success
  end

  test "should show dashboard with a conference" do
    create :conference
    get :index
    assert_response :success
  end

  test "should show dashboard with running workers" do
    work = Sidekiq::Work.new('host:1234', 'tid1', {
      'queue' => 'default',
      'run_at' => Time.now.to_i,
      'payload' => { 'class' => 'ScheduleDownloadWorker', 'args' => [1] }
    })
    workers = Struct.new(:to_a, :size).new([['host:1234', 'tid1', work]], 1)

    Sidekiq::Workers.stub(:new, workers) do
      get :index
    end

    assert_response :success
    assert_includes response.body, 'ScheduleDownloadWorker'
  end
end
