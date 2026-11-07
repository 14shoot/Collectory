require "test_helper"

class PostsControllerTest < ActionDispatch::IntegrationTest
  include Devise::Test::IntegrationHelpers

  # Create complete records here instead of loading the placeholder fixtures.
  self.fixture_table_names = []

  setup do
    @owner = User.create!(name: "投稿者", email: "owner@example.com", password: "password123")
    @other_user = User.create!(name: "別のユーザー", email: "other@example.com", password: "password123")
    category = Category.create!(name: "シール")
    @post = @owner.posts.create!(
      category: category,
      body: "限定シール",
      location: "東京都", google_place_id: "test-place", latitude: 35.68, longitude: 139.76,
      image: fixture_file_upload(Rails.root.join("app/assets/images/no_image.svg"), "image/svg+xml")
    )
  end

  test "signed in user can open new post form" do
    sign_in @owner
    get new_post_url
    assert_response :success
  end

  test "other user can view published post" do
    sign_in @other_user
    get post_url(@post)
    assert_response :success
    assert_select ".post-info-text", text: @post.body
  end

  test "owner can view draft" do
    @post.update!(status: :draft)
    sign_in @owner
    get post_url(@post)
    assert_response :success
    assert_select ".post-info-text", text: @post.body
  end

  test "other user cannot view draft" do
    @post.update!(status: :draft)
    sign_in @other_user
    get post_url(@post)
    assert_response :not_found
    assert_not_includes response.body, @post.body
  end

  test "guest cannot view draft" do
    @post.update!(status: :draft)
    get post_url(@post)
    assert_redirected_to new_user_session_url
  end

  test "owner can edit and update draft" do
    @post.update!(status: :draft)
    sign_in @owner
    get edit_post_url(@post)
    assert_response :success
    patch post_url(@post), params: { post: { body: "更新した下書き" } }
    assert_redirected_to drafts_posts_url
    assert_equal "更新した下書き", @post.reload.body
    assert_predicate @post, :draft?
  end

  test "post index excludes drafts" do
    @post.update!(status: :draft)
    sign_in @owner
    get posts_url
    assert_response :success
    assert_select "a[href='#{post_path(@post)}']", count: 0
  end

  test "owner can edit post" do
    sign_in @owner
    get edit_post_url(@post)
    assert_response :success
  end

  test "owner can update post" do
    sign_in @owner
    patch post_url(@post), params: { post: { body: "更新したシール" } }
    assert_redirected_to post_url(@post)
    assert_equal "更新したシール", @post.reload.body
  end

  test "owner can destroy post" do
    sign_in @owner
    assert_difference "Post.count", -1 do
      delete post_url(@post)
    end
    assert_redirected_to posts_url
  end

  test "other user cannot edit post" do
    sign_in @other_user
    get edit_post_url(@post)
    assert_response :not_found
  end

  test "other user cannot update post" do
    sign_in @other_user
    patch post_url(@post), params: { post: { body: "他人による変更" } }
    assert_response :not_found
    assert_equal "限定シール", @post.reload.body
  end

  test "other user cannot destroy post" do
    sign_in @other_user
    assert_no_difference "Post.count" do
      delete post_url(@post)
    end
    assert_response :not_found
  end

  test "guest cannot edit post" do
    get edit_post_url(@post)
    assert_redirected_to new_user_session_url
  end

  test "guest cannot update post" do
    patch post_url(@post), params: { post: { body: "未ログインでの変更" } }
    assert_redirected_to new_user_session_url
    assert_equal "限定シール", @post.reload.body
  end

  test "guest cannot destroy post" do
    assert_no_difference "Post.count" do
      delete post_url(@post)
    end
    assert_redirected_to new_user_session_url
  end
  test "guest must sign in to view drafts list" do
    get drafts_posts_url
    assert_redirected_to new_user_session_url
  end

  test "drafts list includes only own drafts" do
    @post.update!(status: :draft)
    sign_in @owner
    get drafts_posts_url
    assert_response :success
    assert_select "a[href='#{edit_post_path(@post)}']", count: 1
    sign_out @owner
    sign_in @other_user
    get drafts_posts_url
    assert_response :success
    assert_select "a[href='#{edit_post_path(@post)}']", count: 0
  end

end
