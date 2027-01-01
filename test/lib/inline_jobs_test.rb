require 'test_helper'

class InlineJobsTest < ActiveSupport::TestCase
  class RecordingWorker
    include Sidekiq::Worker
    cattr_accessor :performed, default: []

    def perform(*args)
      raise 'broken job' if args.first == 'fail'

      performed << args
    end
  end

  setup do
    RecordingWorker.performed.clear
    @config = Sidekiq::Config.new
    @config.client_middleware { |chain| chain.add InlineJobs }
    # nothing listens there, so queueing a job would fail
    @config.redis = { url: 'redis://127.0.0.1:1' }
  end

  def push(*args)
    Sidekiq::Testing.disable! do
      Sidekiq::Client.new(config: @config).push('class' => RecordingWorker, 'args' => args)
    end
  end

  test 'runs the job at once and does not queue it' do
    assert_nil push(1, { 'a' => 2 })
    assert_equal [[1, { 'a' => 2 }]], RecordingWorker.performed
  end

  test 'a failing job does not raise' do
    assert_nil push('fail')
    assert_empty RecordingWorker.performed
  end
end
