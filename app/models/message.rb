class Message < ApplicationRecord
    belongs_to :user
    belongs_to :room, touch: true

    validates :content, presence: { message: "を入力してください" }
  end
