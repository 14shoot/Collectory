class Review < ApplicationRecord
  belongs_to :exchange
  belongs_to :reviewer, class_name: "User"
  belongs_to :recipient, class_name: "User"

  validates :score, inclusion: { in: 1..5 }, numericality: { only_integer: true }
  validates :comment, length: { maximum: 300 }
  validates :reviewer_id, uniqueness: { scope: :exchange_id, message: "は評価済みです" }
  validate :completed_exchange_between_participants

  private

  def completed_exchange_between_participants
    return unless exchange && reviewer && recipient
    unless exchange.completed? &&
        [ exchange.owner_id, exchange.requester_id ].sort == [ reviewer_id, recipient_id ].sort &&
        reviewer_id != recipient_id
      errors.add(:base, "双方が完了確認した交換の相手だけを評価できます")
    end
  end
end
