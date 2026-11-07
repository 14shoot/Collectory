# This file is auto-generated from the current state of the database. Instead
# of editing this file, please use the migrations feature of Active Record to
# incrementally modify your database, and then regenerate this schema definition.
#
# This file is the source Rails uses to define your schema when running `bin/rails
# db:schema:load`. When creating a new database, `bin/rails db:schema:load` tends to
# be faster and is potentially less error prone than running all of your
# migrations from scratch. Old migrations may fail to apply correctly if those
# migrations use external dependencies or application code.
#
# It's strongly recommended that you check this file into your version control system.

ActiveRecord::Schema[8.1].define(version: 2026_11_01_010000) do
  create_table "active_storage_attachments", force: :cascade do |t|
    t.bigint "blob_id", null: false
    t.datetime "created_at", null: false
    t.string "name", null: false
    t.bigint "record_id", null: false
    t.string "record_type", null: false
    t.index ["blob_id"], name: "index_active_storage_attachments_on_blob_id"
    t.index ["record_type", "record_id", "name", "blob_id"], name: "index_active_storage_attachments_uniqueness", unique: true
  end

  create_table "active_storage_blobs", force: :cascade do |t|
    t.bigint "byte_size", null: false
    t.string "checksum"
    t.string "content_type"
    t.datetime "created_at", null: false
    t.string "filename", null: false
    t.string "key", null: false
    t.text "metadata"
    t.string "service_name", null: false
    t.index ["key"], name: "index_active_storage_blobs_on_key", unique: true
  end

  create_table "active_storage_variant_records", force: :cascade do |t|
    t.bigint "blob_id", null: false
    t.string "variation_digest", null: false
    t.index ["blob_id", "variation_digest"], name: "index_active_storage_variant_records_uniqueness", unique: true
  end

  create_table "categories", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.string "name", null: false
    t.datetime "updated_at", null: false
  end

  create_table "comments", force: :cascade do |t|
    t.text "comment", null: false
    t.datetime "created_at", null: false
    t.integer "post_id", null: false
    t.datetime "updated_at", null: false
    t.integer "user_id", null: false
    t.index ["post_id"], name: "index_comments_on_post_id"
    t.index ["user_id"], name: "index_comments_on_user_id"
  end

  create_table "entries", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.integer "room_id", null: false
    t.datetime "updated_at", null: false
    t.integer "user_id", null: false
    t.index ["room_id"], name: "index_entries_on_room_id"
    t.index ["user_id", "room_id"], name: "index_entries_on_user_id_and_room_id", unique: true
    t.index ["user_id"], name: "index_entries_on_user_id"
  end

  create_table "exchanges", force: :cascade do |t|
    t.integer "cancelled_by_id"
    t.datetime "created_at", null: false
    t.datetime "owner_confirmed_at"
    t.integer "owner_id", null: false
    t.integer "post_id", null: false
    t.text "proposal", null: false
    t.datetime "requester_confirmed_at"
    t.integer "requester_id", null: false
    t.integer "status", default: 0, null: false
    t.datetime "updated_at", null: false
    t.index ["cancelled_by_id"], name: "index_exchanges_on_cancelled_by_id"
    t.index ["owner_id"], name: "index_exchanges_on_owner_id"
    t.index ["post_id", "requester_id"], name: "index_exchanges_on_post_id_and_requester_id", unique: true
    t.index ["post_id"], name: "index_exchanges_on_post_id"
    t.index ["post_id"], name: "one_committed_exchange_per_post", unique: true, where: "status IN (1, 2)"
    t.index ["requester_id"], name: "index_exchanges_on_requester_id"
    t.check_constraint "owner_id <> requester_id", name: "exchange_different_users"
  end

  create_table "favorites", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.integer "post_id", null: false
    t.datetime "updated_at", null: false
    t.integer "user_id", null: false
    t.index ["post_id"], name: "index_favorites_on_post_id"
    t.index ["user_id", "post_id"], name: "index_favorites_on_user_id_and_post_id", unique: true
    t.index ["user_id"], name: "index_favorites_on_user_id"
  end

  create_table "messages", force: :cascade do |t|
    t.text "content", null: false
    t.datetime "created_at", null: false
    t.string "image_path"
    t.integer "room_id", null: false
    t.datetime "updated_at", null: false
    t.integer "user_id", null: false
    t.index ["room_id"], name: "index_messages_on_room_id"
    t.index ["user_id"], name: "index_messages_on_user_id"
  end

  create_table "post_images", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.string "image_path", null: false
    t.integer "post_id", null: false
    t.datetime "updated_at", null: false
    t.index ["post_id"], name: "index_post_images_on_post_id"
  end

  create_table "posts", force: :cascade do |t|
    t.text "body", null: false
    t.integer "category_id", null: false
    t.datetime "created_at", null: false
    t.string "google_place_id"
    t.integer "kind", default: 0, null: false
    t.decimal "latitude", precision: 10, scale: 7
    t.string "location", null: false
    t.decimal "longitude", precision: 10, scale: 7
    t.text "memo"
    t.string "offered_item"
    t.integer "status", default: 0, null: false
    t.datetime "updated_at", null: false
    t.integer "user_id", null: false
    t.string "wanted_item"
    t.index ["category_id"], name: "index_posts_on_category_id"
    t.index ["kind"], name: "index_posts_on_kind"
    t.index ["user_id"], name: "index_posts_on_user_id"
  end

  create_table "relationships", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.integer "followed_id", null: false
    t.integer "follower_id", null: false
    t.datetime "updated_at", null: false
    t.index ["followed_id"], name: "index_relationships_on_followed_id"
    t.index ["follower_id", "followed_id"], name: "index_relationships_on_follower_id_and_followed_id", unique: true
    t.index ["follower_id"], name: "index_relationships_on_follower_id"
  end

  create_table "reviews", force: :cascade do |t|
    t.text "comment"
    t.datetime "created_at", null: false
    t.integer "exchange_id", null: false
    t.integer "recipient_id", null: false
    t.integer "reviewer_id", null: false
    t.integer "score", null: false
    t.datetime "updated_at", null: false
    t.index ["exchange_id", "reviewer_id"], name: "index_reviews_on_exchange_id_and_reviewer_id", unique: true
    t.index ["exchange_id"], name: "index_reviews_on_exchange_id"
    t.index ["recipient_id"], name: "index_reviews_on_recipient_id"
    t.index ["reviewer_id"], name: "index_reviews_on_reviewer_id"
    t.check_constraint "reviewer_id <> recipient_id", name: "review_different_users"
    t.check_constraint "score BETWEEN 1 AND 5", name: "review_score_range"
  end

  create_table "rooms", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
  end

  create_table "users", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.string "email", null: false
    t.string "encrypted_password", null: false
    t.string "name", null: false
    t.text "profile"
    t.datetime "remember_created_at"
    t.datetime "reset_password_sent_at"
    t.string "reset_password_token"
    t.datetime "updated_at", null: false
    t.index ["email"], name: "index_users_on_email", unique: true
    t.index ["reset_password_token"], name: "index_users_on_reset_password_token", unique: true
  end

  add_foreign_key "active_storage_attachments", "active_storage_blobs", column: "blob_id"
  add_foreign_key "active_storage_variant_records", "active_storage_blobs", column: "blob_id"
  add_foreign_key "comments", "posts"
  add_foreign_key "comments", "users"
  add_foreign_key "entries", "rooms"
  add_foreign_key "entries", "users"
  add_foreign_key "exchanges", "posts"
  add_foreign_key "exchanges", "users", column: "cancelled_by_id"
  add_foreign_key "exchanges", "users", column: "owner_id"
  add_foreign_key "exchanges", "users", column: "requester_id"
  add_foreign_key "favorites", "posts"
  add_foreign_key "favorites", "users"
  add_foreign_key "messages", "rooms"
  add_foreign_key "messages", "users"
  add_foreign_key "post_images", "posts"
  add_foreign_key "posts", "categories"
  add_foreign_key "posts", "users"
  add_foreign_key "relationships", "users", column: "followed_id"
  add_foreign_key "relationships", "users", column: "follower_id"
  add_foreign_key "reviews", "exchanges"
  add_foreign_key "reviews", "users", column: "recipient_id"
  add_foreign_key "reviews", "users", column: "reviewer_id"
end
