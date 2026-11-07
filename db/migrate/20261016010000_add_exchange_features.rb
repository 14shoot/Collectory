class AddExchangeFeatures < ActiveRecord::Migration[8.1]
  def change
    add_column :posts, :kind, :integer, null: false, default: 0
    add_column :posts, :offered_item, :string
    add_column :posts, :wanted_item, :string
    add_index :posts, :kind

    create_table :exchanges do |t|
      t.references :post, null: false, foreign_key: true
      t.references :owner, null: false, foreign_key: { to_table: :users }
      t.references :requester, null: false, foreign_key: { to_table: :users }
      t.integer :status, null: false, default: 0
      t.text :proposal, null: false
      t.datetime :owner_confirmed_at
      t.datetime :requester_confirmed_at
      t.timestamps
    end
    add_index :exchanges, [ :post_id, :requester_id ], unique: true
    add_index :exchanges, :post_id, unique: true, where: "status IN (1, 2)", name: "one_committed_exchange_per_post"
    add_check_constraint :exchanges, "owner_id <> requester_id", name: "exchange_different_users"

    create_table :reviews do |t|
      t.references :exchange, null: false, foreign_key: true
      t.references :reviewer, null: false, foreign_key: { to_table: :users }
      t.references :recipient, null: false, foreign_key: { to_table: :users }
      t.integer :score, null: false
      t.text :comment
      t.timestamps
    end
    add_index :reviews, [ :exchange_id, :reviewer_id ], unique: true
    add_check_constraint :reviews, "score BETWEEN 1 AND 5", name: "review_score_range"
    add_check_constraint :reviews, "reviewer_id <> recipient_id", name: "review_different_users"
  end
end
