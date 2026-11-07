class Exchange < ApplicationRecord
  belongs_to :post
  belongs_to :owner, class_name: "User"
  belongs_to :requester, class_name: "User"
  belongs_to :cancelled_by, class_name: "User", optional: true
  has_many :reviews, dependent: :destroy

  enum :status, { pending: 0, accepted: 1, completed: 2, rejected: 3, cancelled: 4 }
  scope :involving, ->(user) { where(owner: user).or(where(requester: user)) }
  scope :committed, -> { where(status: [ :accepted, :completed ]) }

  def self.needing_action(user)
    pending.where(owner: user)
      .or(accepted.where(owner: user, owner_confirmed_at: nil))
      .or(accepted.where(requester: user, requester_confirmed_at: nil))
      .or(completed.involving(user).where.not(id: Review.where(reviewer: user).select(:exchange_id)))
  end

  def self.waiting_for_partner(user)
    pending.where(requester: user)
      .or(accepted.where(owner: user).where.not(owner_confirmed_at: nil))
      .or(accepted.where(requester: user).where.not(requester_confirmed_at: nil))
  end

  def self.finished_for(user)
    involving(user).where(status: [:rejected, :cancelled])
      .or(completed.involving(user).where(id: Review.where(reviewer: user).select(:exchange_id)))
  end

  validates :proposal, presence: true, length: { maximum: 500 }
  validates :requester_id, uniqueness: { scope: :post_id, message: "はこの募集に申請済みです" }
  validate :valid_participants

  def self.request!(post, user, proposal)
    post.with_lock do
      existing = post.exchanges.find_by(requester: user)
      exchange = existing || new(post: post, owner: post.user, requester: user)
      if existing && !existing.reapplicable_by?(user)
        exchange.errors.add(:base, "この募集には申請済みのため再申請できません")
        raise ActiveRecord::RecordInvalid, exchange
      end
      exchange.assign_attributes(proposal: proposal, status: :pending, cancelled_by: nil,
        owner_confirmed_at: nil, requester_confirmed_at: nil)
      unless post.accepting_exchanges?
        exchange.errors.add(:base, "この投稿は交換を募集していません")
        raise ActiveRecord::RecordInvalid, exchange
      end
      exchange.save!
      exchange
    end
  end

  def reapplicable_by?(user)
    cancelled? && requester_id == user.id && cancelled_by_id == user.id && post.accepting_exchanges?
  end

  def partner_for(user)
    raise ActiveRecord::RecordNotFound unless [ owner_id, requester_id ].include?(user.id)
    user.id == owner_id ? requester : owner
  end

  def transition!(user, action)
    partner_for(user)
    post.with_lock do
      reload
      case action
      when "accept", "reject"
        raise ActiveRecord::RecordNotFound unless user.id == owner_id
        invalid_transition! unless pending? && post.accepting_exchanges?
        update!(status: action == "accept" ? :accepted : :rejected)
        if accepted?
          post.exchanges.pending.where.not(id: id).update_all(status: self.class.statuses[:rejected], updated_at: Time.current)
        end
      when "cancel"
        invalid_transition! unless pending? || accepted?
        update!(status: :cancelled, cancelled_by: user)
      when "confirm"
        invalid_transition! unless accepted?
        attribute = user.id == owner_id ? :owner_confirmed_at : :requester_confirmed_at
        self[attribute] ||= Time.current
        self.status = :completed if owner_confirmed_at && requester_confirmed_at
        save!
      else
        invalid_transition!
      end
    end
  end

  private

  def valid_participants
    errors.add(:base, "自分の募集には申請できません") if owner_id == requester_id
    errors.add(:base, "募集者が一致しません") if post && owner_id != post.user_id
  end

  def invalid_transition!
    errors.add(:base, "現在の状態ではこの操作はできません")
    raise ActiveRecord::RecordInvalid, self
  end
end
