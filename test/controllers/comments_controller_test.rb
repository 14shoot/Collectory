require "test_helper"

class CommentsControllerTest < ActionDispatch::IntegrationTest
  include Devise::Test::IntegrationHelpers
  self.fixture_table_names = []

  setup do
    @owner = User.create!(name: "投稿者", email: "owner@example.com", password: "password123")
    @other = User.create!(name: "他人", email: "other@example.com", password: "password123")
    category = Category.create!(name: "シール")
    @post = @owner.posts.create!(category: category, body: "秘密の下書き", location: "東京都", google_place_id: "test-place", latitude: 35.68, longitude: 139.76,
      image: fixture_file_upload(Rails.root.join("app/assets/images/no_image.svg"), "image/svg+xml"))
  end

  test "signed in user can comment on published post" do
    sign_in @other
    assert_difference "Comment.count", 1 do
      post post_comments_url(@post), params: { comment: { comment: "こんにちは", user_id: @owner.id } }
    end
    assert_redirected_to post_url(@post)
    assert_equal @other, Comment.last.user
  end

  test "only owner can comment on draft including invalid submissions" do
    @post.update!(status: :draft)
    sign_in @other
    ["こんにちは", ""].each do |body|
      sign_in @other
      assert_no_difference "Comment.count" do
        post post_comments_url(@post), params: { comment: { comment: body } }
      end
      assert_response :not_found
      assert_not_includes response.body, @post.body
    end
    sign_out @other
    sign_in @owner
    assert_difference "Comment.count", 1 do
      post post_comments_url(@post), params: { comment: { comment: "自分のメモ" } }
    end
    assert_redirected_to post_url(@post)
  end

  test "only comment author can delete comment" do
    comment = @post.comments.create!(user: @other, comment: "コメント")
    sign_in @owner
    assert_no_difference "Comment.count" do
      delete post_comment_url(@post, comment)
    end
    assert_response :not_found
    sign_out @owner
    sign_in @other
    assert_difference "Comment.count", -1 do
      delete post_comment_url(@post, comment)
    end
    assert_redirected_to post_url(@post)
  end

  test "comment author cannot operate on another users draft" do
    comment = @post.comments.create!(user: @other, comment: "コメント")
    @post.update!(status: :draft)
    sign_in @other
    assert_no_difference "Comment.count" do
      delete post_comment_url(@post, comment)
    end
    assert_response :not_found
  end

  test "wrong parent post or missing comment returns not found" do
    comment = @post.comments.create!(user: @owner, comment: "コメント")
    sign_in @owner
    assert_no_difference "Comment.count" do
      delete post_comment_url(@post.id + 100, comment)
      assert_response :not_found
      sign_in @owner
      delete post_comment_url(@post, comment.id + 100)
      assert_response :not_found
    end
  end

  test "guest cannot create or delete comments" do
    comment = @post.comments.create!(user: @owner, comment: "コメント")
    assert_no_difference "Comment.count" do
      post post_comments_url(@post), params: { comment: { comment: "コメント" } }
      assert_redirected_to new_user_session_url
      delete post_comment_url(@post, comment)
      assert_redirected_to new_user_session_url
    end
  end
end
