require "test_helper"
require_relative "../support/collection_records"

class ListingSortTest < ActionDispatch::IntegrationTest
  include Devise::Test::IntegrationHelpers
  include CollectionRecords
  self.fixture_table_names = []

  test "each listing sorts filtered results by likes or newest" do
    viewer = create_user("sort_viewer")
    author = create_user("sort_author")
    @category = Category.create!(name: "並び替えテスト")
    sale_old = create_post(author, body: "対象商品", created_at: 2.days.ago)
    sale_new = create_post(author, body: "対象商品", created_at: 1.day.ago)
    offer_old = create_post(author, body: "対象交換", kind: :exchange_offer, offered_item: "対象交換", wanted_item: "希望", created_at: 2.days.ago)
    offer_new = create_post(author, body: "対象交換", kind: :exchange_offer, offered_item: "対象交換", wanted_item: "希望", created_at: 1.day.ago)
    viewer.favorites.create!(post: sale_old)
    viewer.favorites.create!(post: offer_old)
    sign_in viewer

    [[posts_path, sale_old, sale_new], [offers_posts_path, offer_old, offer_new]].each do |path, older, newer|
      get path, params: { search: "対象", category_id: @category.id, sort: "likes" }
      assert_response :success
      assert_select ".post-index-link" do |links|
        assert_equal [post_path(older), post_path(newer)], links.map { |link| link["href"] }
      end
      assert_select "input[name=sort][value=likes]"
      assert_select ".listing-sort a[aria-current=page]", text: "いいね順"
      assert_select ".listing-sort a", text: "新着順" do |links|
        assert_includes links.first["href"], "search="
        assert_includes links.first["href"], "category_id="
      end
      get path, params: { search: "対象", sort: "newest" }
      assert_select ".post-index-link" do |links|
        assert_equal [post_path(newer), post_path(older)], links.map { |link| link["href"] }
      end
    end
  end
end
