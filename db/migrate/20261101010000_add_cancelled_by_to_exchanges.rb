class AddCancelledByToExchanges < ActiveRecord::Migration[8.1]
  def change
    add_reference :exchanges, :cancelled_by, foreign_key: { to_table: :users }
  end
end
