class Post < ApplicationRecord
  has_one_attached :image
  belongs_to :user
  belongs_to :category
  has_many :comments, dependent: :destroy
  has_many :favorites, dependent: :destroy
  has_many :exchanges, dependent: :destroy
  before_destroy :protect_committed_exchange, prepend: true

  before_validation { self.google_place_id = google_place_id.presence }

  validates :location, presence: true, if: :information?
  validates :location, length: { maximum: 500 }
  validates :google_place_id, presence: true, length: { maximum: 255 }, if: :map_location_required?
  validates :latitude, numericality: { greater_than_or_equal_to: -90, less_than_or_equal_to: 90 }, if: :map_location_required?
  validates :longitude, numericality: { greater_than_or_equal_to: -180, less_than_or_equal_to: 180 }, if: :map_location_required?
  validates :body, presence: true, length: { maximum: 195}
  validates :memo, length: { maximum: 100 }
  validates :image, presence: true

  enum :status, { published: 0, draft: 1 } 

  enum :kind, { information: 0, exchange_offer: 1 }, validate: true
  validates :offered_item, presence: true, length: { maximum: 195 }, if: :exchange_offer?
  validates :wanted_item, presence: true, length: { maximum: 100 }, if: :exchange_offer?
  validate :protect_committed_edit, on: :update

  scope :popular, -> {
    order(Arel.sql("(SELECT COUNT(*) FROM favorites WHERE favorites.post_id = posts.id) DESC"))
      .order(created_at: :desc, id: :desc)
  }

  def self.recommended_for(user)
    liked_ids = user.favorites.select(:post_id)
    categories = user.posts.published.pluck(:category_id) + published.where(id: liked_ids).pluck(:category_id)
    candidates = published.where.not(user_id: user.id).where.not(id: liked_ids)
    categories.empty? ? candidates : candidates.where(category_id: categories.uniq)
  end

  def accepting_exchanges?
    published? && exchange_offer? && !exchanges.committed.exists?
  end

  def committed_exchange?
    exchanges.committed.exists?
  end

  scope :visible_to, ->(user) { published.or(where(user_id: user.id)) }

  def favorited_by?(user)
    favorites.where(user_id: user.id).exists?
  end
  private

  def map_location_required?
    return false unless information?
    new_record? || google_place_id.present? || latitude.present? || longitude.present? ||
      will_save_change_to_location? || will_save_change_to_google_place_id? ||
      will_save_change_to_latitude? || will_save_change_to_longitude?
  end

  def protect_committed_edit
    errors.add(:base, "交換中・交換完了の投稿は変更できません") if committed_exchange? && changed?
  end

  def protect_committed_exchange
    return unless committed_exchange?
    errors.add(:base, "交換中・交換完了の投稿は削除できません")
    throw :abort
  end
end
