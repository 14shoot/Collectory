require "test_helper"

class RoomsControllerTest < ActionDispatch::IntegrationTest
  include Devise::Test::IntegrationHelpers

  self.fixture_table_names = []

  setup do
    @participant = User.create!(name: "参加者", email: "participant@example.com", password: "password123")
    @partner = User.create!(name: "相手", email: "partner@example.com", password: "password123")
    @outsider = User.create!(name: "第三者", email: "outsider@example.com", password: "password123")
    @room = Room.create!
    @room.entries.create!(user: @participant)
    @room.entries.create!(user: @partner)
    @message = @room.messages.create!(user: @partner, content: "参加者だけのメッセージ")
  end

  test "normal DM requires outgoing follow and refuses self or incoming follow only" do
    sign_in @participant
    @outsider.follow(@participant.id)
    [@outsider, @participant].each do |target|
      assert_no_difference ["Room.count", "Entry.count"] do
        post rooms_url, params: { user_id: target.id }
      end
      assert_redirected_to user_url(target)
    end
    @participant.follow(@outsider.id)
    assert_difference "Room.count", 1 do
      assert_difference "Entry.count", 2 do
        post rooms_url, params: { user_id: @outsider.id }
      end
    end
    room = Room.order(:id).last
    assert_redirected_to room_url(room)
    assert_equal [@participant.id, @outsider.id].sort, room.user_ids.sort
    assert_no_difference "Room.count" do
      post rooms_url, params: { user_id: @outsider.id }
    end
    assert_redirected_to room_url(room)
    @participant.unfollow(@outsider.id)
    get room_url(room)
    assert_response :success
    post messages_url, params: { message: { room_id: room.id, content: "続きの相談" } }
    assert_redirected_to room_url(room)
  end

  test "normal DM reuses an existing room and guests cannot create rooms" do
    sign_in @participant
    @participant.follow(@partner.id)
    assert_no_difference "Room.count" do
      post rooms_url, params: { user_id: @partner.id }
    end
    assert_redirected_to room_url(@room)
    sign_out @participant
    assert_no_difference "Room.count" do
      post rooms_url, params: { user_id: @partner.id }
    end
    assert_redirected_to new_user_session_url
  end

  test "both participants can view conversation" do
    [@participant, @partner].each do |user|
      sign_in user
      get room_url(@room)
      assert_response :success
      assert_includes response.body, @message.content
      sign_out user
    end
  end

  test "outsider cannot view conversation" do
    sign_in @outsider
    get room_url(@room)
    assert_response :not_found
    assert_not_includes response.body, @message.content
  end

  test "guest must sign in to view conversation" do
    get room_url(@room)
    assert_redirected_to new_user_session_url
  end

  test "room index excludes conversations user has not joined" do
    sign_in @outsider
    get rooms_url
    assert_response :success
    assert_select "a[href='#{room_path(@room)}']", count: 0
    assert_not_includes response.body, @message.content
  end
end
