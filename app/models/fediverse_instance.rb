# frozen_string_literal: true

# Our registration as OAuth client on a server with the Mastodon API
class FediverseInstance < ApplicationRecord
  validates :host, presence: true, uniqueness: true
end
