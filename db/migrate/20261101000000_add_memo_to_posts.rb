class AddMemoToPosts < ActiveRecord::Migration[8.1]
  def change
    add_column :posts, :memo, :text
  end
end
