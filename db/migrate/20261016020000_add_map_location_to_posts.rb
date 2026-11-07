class AddMapLocationToPosts < ActiveRecord::Migration[8.1]
  def change
    add_column :posts, :google_place_id, :string
    add_column :posts, :latitude, :decimal, precision: 10, scale: 7
    add_column :posts, :longitude, :decimal, precision: 10, scale: 7
  end
end
