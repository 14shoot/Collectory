# bin/rails db:seed で実行される初期データ投入ファイル
# 何度実行しても同じ結果になるよう find_or_create_by! を使う（冪等性）

category_names = [
  "トレーディングカード",
  "ガチャガチャ",
  "フィギュア",
  "アクリルスタンド",
  "缶バッジ",
  "キーホルダー",
  "ぬいぐるみ",
  "シール",
  "その他"
]

category_names.each do |name|
  Category.find_or_create_by!(name: name)
end

puts "Created #{Category.count} categories"

user = User.find_or_create_by!(email: "test@example.com") do |user|
  user.name = "テストユーザー"
  user.profile = "開発用アカウント"
  user.password = "password"
end

puts "Created #{User.count} users"

post = user.posts.find_or_initialize_by(
  body: "サンプル：猫のキーホルダー"
)

if post.new_record? || !post.image.attached? || !post.image.blob.service.exist?(post.image.blob.key)
  post.category = Category.find_by!(name: "シール")
  post.status = :published
  post.kind = :exchange_offer
  post.location = ""
  post.offered_item = "猫のシール"
  post.wanted_item = "犬のキーホルダー"
  post.memo = "画面確認用のサンプル投稿です"

  File.open(Rails.root.join("db/seed_image/sample.png")) do |file|
    post.image.attach(
      io: file,
      filename: "sample.png",
      content_type: "image/png"
    )
    post.save!
  end
end

# ① DMの相手を作成
partner = User.find_or_create_by!(email: "partner@example.com") do |u|
  u.name = "サンプルの相手"
  u.profile = "DMの画面確認用アカウント"
  u.password = "password"
end

# ② テストユーザーが相手をフォロー
user.follower.find_or_create_by!(followed_id: partner.id)

# ③ 2人のDMルームを作成（既存のルームがあれば再利用）
room = Room.find_or_create_between!(user, partner)

# ④ サンプルメッセージを作成
sample_messages = [
  [user, "こんにちは！投稿を見ました。交換は可能ですか？"],
  [partner, "こんにちは！はい、交換できます。"],
  [user, "ありがとうございます。犬のキーホルダーと交換したいです。"],
  [partner, "ぜひお願いします！詳細を相談しましょう。"]
]

sample_messages.each do |sender, content|
  room.messages.find_or_create_by!(
    user: sender,
    content: content
  )
end

puts "サンプルDMを作成しました"
