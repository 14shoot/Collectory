require "test_helper"

class MessagesControllerTest < ActionDispatch::IntegrationTest
  include Devise::Test::IntegrationHelpers

  self.fixture_table_names = []

  setup do
    @participant = User.create!(name: "参加者", email: "participant@example.com", password: "password123")
    @partner = User.create!(name: "相手", email: "partner@example.com", password: "password123")
    @outsider = User.create!(name: "第三者", email: "outsider@example.com", password: "password123")
    @room = Room.create!
    @room.entries.create!(user: @participant)
    @room.entries.create!(user: @partner)
  end

  test "both participants can send messages and update room timestamp" do
    [@participant, @partner].each do |user|
      sign_in user
      previous_update = @room.reload.updated_at
      travel_to previous_update + 1.minute do
        assert_difference "Message.count", 1 do
          post messages_url, params: { message: { room_id: @room.id, content: "こんにちは", user_id: @outsider.id } }
        end
        assert_redirected_to room_url(@room)
        message = @room.messages.order(:id).last
        assert_equal user, message.user
        assert_equal "こんにちは", message.content
        assert_operator @room.reload.updated_at, :>, previous_update
      end
      sign_out user
    end
  end

  test "outsider cannot send to room by supplying its id" do
    sign_in @outsider
    previous_update = @room.updated_at
    assert_no_difference "Message.count" do
      post messages_url, params: { message: { room_id: @room.id, content: "不正な送信" } }
    end
    assert_response :not_found
    assert_equal previous_update, @room.reload.updated_at
  end

  test "guest cannot send messages" do
    assert_no_difference "Message.count" do
      post messages_url, params: { message: { room_id: @room.id, content: "未ログイン" } }
    end
    assert_redirected_to new_user_session_url
  end

  test "blank messages show error and preserve conversation without saving" do
    existing = @room.messages.create!(user: @partner, content: "既存の会話")
    sign_in @participant
    ["", "   \n", nil].each do |content|
      assert_no_difference "Message.count" do
        post messages_url, params: { message: { room_id: @room.id, content: content } }
      end
      assert_response :unprocessable_entity
      assert_select "[role='alert']", text: /メッセージを入力してください/
      assert_includes response.body, existing.content
      assert_select "input[name='message[room_id]'][value='#{@room.id}']"
    end
  end
end
