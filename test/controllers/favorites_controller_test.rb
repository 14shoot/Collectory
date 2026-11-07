require "test_helper"

class FavoritesControllerTest < ActionDispatch::IntegrationTest
  include Devise::Test::IntegrationHelpers
  self.fixture_table_names = []

  setup do
    @owner = User.create!(name: "投稿者", email: "owner@example.com", password: "password123")
    @other = User.create!(name: "他人", email: "other@example.com", password: "password123")
    category = Category.create!(name: "シール")
    @post = @owner.posts.create!(category: category, body: "秘密の下書き", location: "東京都", google_place_id: "test-place", latitude: 35.68, longitude: 139.76,
      image: fixture_file_upload(Rails.root.join("app/assets/images/no_image.svg"), "image/svg+xml"))
  end

  test "user can favorite and unfavorite published post without affecting others" do
    existing = @owner.favorites.create!(post: @post)
    sign_in @other
    assert_difference "Favorite.count", 1 do
      post post_favorites_url(@post)
    end
    assert_redirected_to post_url(@post)
    assert_difference "Favorite.count", -1 do
      delete post_favorites_url(@post)
    end
    assert_redirected_to post_url(@post)
    assert Favorite.exists?(existing.id)
    assert_no_difference "Favorite.count" do
      delete post_favorites_url(@post)
    end
    assert_response :not_found
  end

  test "other user cannot favorite or unfavorite draft" do
    @other.favorites.create!(post: @post)
    @post.update!(status: :draft)
    sign_in @other
    assert_no_difference "Favorite.count" do
      post post_favorites_url(@post)
      assert_response :not_found
      sign_in @other
      delete post_favorites_url(@post)
      assert_response :not_found
    end
  end

  test "owner can favorite own draft" do
    @post.update!(status: :draft)
    sign_in @owner
    assert_difference "Favorite.count", 1 do
      post post_favorites_url(@post)
    end
    assert_redirected_to post_url(@post)
    assert_difference "Favorite.count", -1 do
      delete post_favorites_url(@post)
    end
  end

  test "guest cannot favorite or unfavorite" do
    assert_no_difference "Favorite.count" do
      post post_favorites_url(@post)
      assert_redirected_to new_user_session_url
      delete post_favorites_url(@post)
      assert_redirected_to new_user_session_url
    end
  end
end
