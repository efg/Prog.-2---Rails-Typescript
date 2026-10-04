# Sample message returned by GET /messages (seeded data - see db/seeds.rb).
class Message < ApplicationRecord
  validates :title, presence: true
  validates :key, presence: true, uniqueness: true
end
