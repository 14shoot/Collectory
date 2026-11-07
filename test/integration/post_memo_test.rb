require "test_helper"
require_relative "../support/collection_records"

class PostMemoTest < ActionDispatch::IntegrationTest
  include Devise::Test::IntegrationHelpers
  include CollectionRecords
  self.fixture_table_names = []

  setup do
    @user = create_user("memo_writer")
    @category = Category.create!(name: "シール")
    sign_in @user
  end

  test "memo can be created displayed edited and cleared for either post kind" do
    %w[information exchange_offer].each do |kind|
      memo = "2階の売り場\n<script>alert('test')</script>"
      assert_difference "Post.count", 1 do
        post posts_url, params: { post: {
          category_id: @category.id, body: "シール", kind: kind, wanted_item: "青色",
          location: "東京駅", google_place_id: "test-place", latitude: 35.68, longitude: 139.76,
          memo: memo, image: fixture_file_upload(Rails.root.join("app/assets/images/no_image.svg"), "image/svg+xml")
        } }
      end
      record = Post.order(:id).last
      assert_equal memo, record.memo
      get post_url(record)
      assert_response :success
      assert_select "p.post-info-text" do |elements|
        assert_includes elements.map(&:text), memo
      end
      assert_select "script", text: "alert('test')", count: 0

      get edit_post_url(record)
      assert_select "textarea[name='post[memo]']", text: memo
      patch post_url(record), params: { post: { memo: "青色を希望" } }
      assert_redirected_to post_url(record)
      assert_equal "青色を希望", record.reload.memo
      patch post_url(record), params: { post: { memo: "" } }
      assert_redirected_to post_url(record)
      assert_equal "", record.reload.memo
    end
  end

  test "memo length is limited without overwriting saved content" do
    record = create_post(@user, memo: "あ" * 100)
    patch post_url(record), params: { post: { memo: "あ" * 101 } }
    assert_response :unprocessable_entity
    assert_includes response.body, "メモは100文字以内で入力してください"
    assert_equal "あ" * 100, record.reload.memo
  end
end
