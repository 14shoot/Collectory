require "test_helper"

class UsersControllerTest < ActionDispatch::IntegrationTest
  include Devise::Test::IntegrationHelpers

  self.fixture_table_names = []

  setup do
    @owner = User.create!(name: "投稿者", email: "owner@example.com", password: "password123")
    @other_user = User.create!(name: "別のユーザー", email: "other@example.com", password: "password123")
    category = Category.create!(name: "シール")
    @published_post = @owner.posts.create!(
      category: category, body: "公開シール", location: "東京都", google_place_id: "test-place", latitude: 35.68, longitude: 139.76,
      image: fixture_file_upload(Rails.root.join("app/assets/images/no_image.svg"), "image/svg+xml")
    )
    @draft = @owner.posts.create!(
      category: category, body: "下書きシール", location: "大阪府", google_place_id: "test-osaka", latitude: 34.69, longitude: 135.50, status: :draft,
      image: fixture_file_upload(Rails.root.join("app/assets/images/no_image.svg"), "image/svg+xml")
    )
  end

  test "signed in user can view user index" do
    sign_in @other_user
    get users_url
    assert_response :success
  end

  test "owner sees published posts and drafts on own profile" do
    sign_in @owner
    get user_url(@owner)
    assert_response :success
    assert_select "a[href='#{post_path(@published_post)}']", count: 1
    assert_select "a[href='#{post_path(@draft)}']", count: 1
    assert_select "nav[aria-label='自分の活動'] a", count: 3
    assert_select ".dashboard-stat-posts strong", text: "2"
  end

  test "other user sees only published posts on profile" do
    sign_in @other_user
    get user_url(@owner)
    assert_response :success
    assert_select "a[href='#{post_path(@published_post)}']", count: 1
    assert_select "a[href='#{post_path(@draft)}']", count: 0
    assert_not_includes response.body, @draft.location
    assert_select "nav[aria-label='自分の活動']", count: 0
    assert_select "a[href='#{edit_user_path(@owner)}']", count: 0
    assert_select ".dashboard-stat-posts strong", text: "1"
  end

  test "profile totals received favorites across posts and reflects removal" do
    sign_in @other_user
    get user_url(@owner)
    assert_select "#received-favorites strong", text: "0"
    @other_user.favorites.create!(post: @published_post)
    @other_user.favorites.create!(post: @draft)
    @owner.favorites.create!(post: @published_post)
    get user_url(@owner), params: { page: 2 }
    assert_select "#received-favorites strong", text: "3"
    get user_url(@other_user)
    assert_select "#received-favorites strong", text: "0"
    delete post_favorites_url(@published_post)
    get user_url(@owner)
    assert_select "#received-favorites strong", text: "2"
  end

  test "guest must sign in to view profile" do
    get user_url(@owner)
    assert_redirected_to new_user_session_url
  end
  test "owner can edit and update profile" do
    sign_in @owner
    get edit_user_url(@owner)
    assert_response :success
    patch user_url(@owner), params: { user: { name: "新しい名前", profile: "自己紹介" } }
    assert_redirected_to user_url(@owner)
    assert_equal "新しい名前", @owner.reload.name
    assert_equal "自己紹介", @owner.profile
  end

  test "other user cannot edit or update profile" do
    sign_in @other_user
    get edit_user_url(@owner)
    assert_response :not_found
    sign_in @other_user
    original = @owner.attributes
    patch user_url(@owner), params: { user: { name: "不正変更", email: "changed@example.com", profile: "変更" } }
    assert_response :not_found
    assert_equal original, @owner.reload.attributes
  end

  test "guest cannot edit or update profile" do
    get edit_user_url(@owner)
    assert_redirected_to new_user_session_url
    patch user_url(@owner), params: { user: { name: "不正変更" } }
    assert_redirected_to new_user_session_url
    assert_equal "投稿者", @owner.reload.name
  end

end
