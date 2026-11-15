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

# 投稿とDMの相手を作成
partner = User.find_or_create_by!(email: "partner@example.com") do |u|
  u.name = "サンプルの相手"
  u.profile = "DMの画面確認用アカウント"
  u.password = "password"
end

puts "Created #{User.count} users"

sample_posts = [
  ["猫のキーホルダー", "キーホルダー", "犬のキーホルダー", "cat_keychain.png"],
  ["花柄のシール", "シール", "動物柄のシール", "flower_stickers.png"],
  ["うさぎのぬいぐるみ", "ぬいぐるみ", "くまのぬいぐるみ", "rabbit_plush.png"]
]

sample_posts.each_with_index do |(title, category, wanted_item, filename), index|
  owner = index.zero? ? user : partner
  post = Post.where(user_id: [user.id, partner.id]).find_or_initialize_by(body: "サンプル：#{title}")
  if post.persisted? && post.user_id != owner.id && post.exchanges.exists?
    raise "交換申請のあるサンプル投稿の投稿者は変更できません: #{post.body}"
  end
  post.user = owner

  if post.new_record?
    post.assign_attributes(
      category: Category.find_by!(name: category),
      status: :published, kind: :exchange_offer, location: "",
      offered_item: title, wanted_item: wanted_item,
      memo: "画面確認用のサンプル投稿です"
    )
  end

  # 初回と、従来の共通画像からの切り替え時だけ画像を保存する。
  if !post.image.attached? || post.image.filename.to_s == "sample.png" ||
      !post.image.blob.service.exist?(post.image.blob.key)
    File.open(Rails.root.join("db/seed_image", filename)) do |file|
      post.image.attach(io: file, filename: filename, content_type: "image/png")
      post.save!
    end
  end
  post.save! if post.changed?
end

# 旧バージョンのサンプルだけを整理する。通常の投稿は対象にしない。
obsolete_titles = ["サンプル：星柄の缶バッジ"] +
  ["猫のキーホルダー", "花柄のシール", "うさぎのぬいぐるみ", "星柄の缶バッジ"].map do |title|
    "サンプル（情報提供）：#{title}"
  end
user.posts.where(body: obsolete_titles).find_each(&:destroy!)

information_posts = [
  ["ミニチュア喫茶店のガチャ", "ガチャガチャ", "cafe_capsule.png",
   "⚪︎⚪︎玩具店（架空・地図はデモ位置）", "【架空の入荷情報】クリームソーダとプリンのミニチュアが登場。画面確認用で、実際の在庫情報ではありません。"],
  ["花のアクリルスタンド", "アクリルスタンド", "flower_acrylic.png",
   "××雑貨店（架空・地図はデモ位置）", "【架空の展示情報】チューリップとデイジーを描いたアクリルスタンド。画面確認用で、実際の販売情報ではありません。"],
  ["森の動物トレーディングカード", "トレーディングカード", "woodland_cards.png",
   "△△カード店（架空・地図はデモ位置）", "【架空の商品情報】キツネ・リス・フクロウのカードシリーズ。画面確認用で、実際の販売情報ではありません。"]
]

# 場所・座標は画面確認用で、実際の販売情報ではない。
information_posts.each_with_index do |(title, category, filename, location, memo), index|
  owner = index < 2 ? user : partner
  post = Post.where(user_id: [user.id, partner.id]).find_or_initialize_by(
    body: "サンプル（情報提供）：#{title}"
  )
  post.user = owner

  if post.new_record?
    post.assign_attributes(
      category: Category.find_by!(name: category),
      status: :published, kind: :information,
      location: location,
      google_place_id: "seed-demo-location",
      latitude: 35.6812, longitude: 139.7671,
      memo: memo
    )
  end

  if !post.image.attached? || !post.image.blob.service.exist?(post.image.blob.key)
    File.open(Rails.root.join("db/seed_image", filename)) do |file|
      post.image.attach(io: file, filename: filename, content_type: "image/png")
      post.save!
    end
  end
  post.save! if post.changed?
end

puts "情報提供のサンプルを用意しました"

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
