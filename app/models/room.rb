class Room < ApplicationRecord
  has_many :entries, dependent: :destroy
  has_many :users, through: :entries
  has_many :messages, dependent: :destroy

  # 呼び出し元で開始条件を確認し、通常DMと交換DMで同じ部屋を使う。
  def self.find_or_create_between!(first_user, second_user)
    raise ArgumentError, "自分自身とのDMは作成できません" if first_user.id == second_user.id

    # 両方の入口から同時に作成されても、同じユーザーのロックで直列化する。
    User.find([first_user.id, second_user.id].min).with_lock do
      room = first_user.rooms.where(id: second_user.rooms.select(:id)).first
      room || create!.tap do |new_room|
        new_room.entries.create!(user: first_user)
        new_room.entries.create!(user: second_user)
      end
    end
  end
end
