require "test_helper"
require_relative "../support/collection_records"

class MapLocationTest < ActionDispatch::IntegrationTest
  include Devise::Test::IntegrationHelpers
  include CollectionRecords
  self.fixture_table_names = []

  setup do
    @user = create_user("map-user")
    @category = Category.create!(name: "シール")
    sign_in @user
  end

  test "new form uses map picker instead of free text location" do
    get new_post_url
    assert_response :success
    assert_select "[data-controller='place-picker'][data-place-picker-editable-value='true']"
    assert_select "input[type='hidden'][name='post[location]']"
    assert_select "input[type='text'][name='post[location]']", count: 0
  end

  test "selected location and coordinates are saved and shown on detail and edit" do
    attributes = post_attributes
    assert_difference "Post.count", 1 do
      post posts_url, params: { post: attributes }
    end
    saved = Post.last
    assert_redirected_to posts_url
    assert_equal attributes[:location], saved.location
    assert_equal "place-tokyo-station", saved.google_place_id
    assert_in_delta 35.681236, saved.latitude, 0.0000001
    assert_in_delta 139.767125, saved.longitude, 0.0000001
    get post_url(saved)
    assert_response :success
    assert_select "[data-controller='place-picker'][data-place-picker-editable-value='false']"
    assert_select "a[href*='query_place_id=place-tokyo-station']"
    get edit_post_url(saved)
    assert_select "input[name='post[google_place_id]'][value='place-tokyo-station']"
    assert_select "input[name='post[location]'][value='#{saved.location}']"
  end

  test "new posts cannot be saved with only typed text or invalid coordinates" do
    [ { google_place_id: "", latitude: "", longitude: "" }, { latitude: 91 }, { longitude: -181 } ].each do |invalid|
      assert_no_difference "Post.count" do
        post posts_url, params: { post: post_attributes.merge(invalid) }
      end
      assert_response :unprocessable_entity
    end
  end

  test "validation errors retain selected location" do
    post posts_url, params: { post: post_attributes.merge(body: "") }
    assert_response :unprocessable_entity
    assert_select "input[name='post[google_place_id]'][value='place-tokyo-station']"
  end

  test "legacy posts remain editable without requiring map selection until location changes" do
    legacy = create_post(@user)
    legacy.update_columns(google_place_id: nil, latitude: nil, longitude: nil)
    patch post_url(legacy), params: { post: { body: "更新", location: legacy.location, google_place_id: "", latitude: "", longitude: "" } }
    assert_redirected_to post_url(legacy)
    assert_equal "更新", legacy.reload.body
    get post_url(legacy)
    assert_response :success
    assert_select "[data-controller='place-picker']", count: 0
    assert_select "a[href*='www.google.com/maps/search/']"
    patch post_url(legacy), params: { post: { location: "別の場所" } }
    assert_response :unprocessable_entity
    assert_equal "東京都", legacy.reload.location
  end

  test "selected location can be replaced but not stripped of its coordinates" do
    saved = create_post(@user)
    patch post_url(saved), params: { post: { location: "大阪駅", google_place_id: "osaka", latitude: 34.702, longitude: 135.495 } }
    assert_redirected_to post_url(saved)
    assert_equal "osaka", saved.reload.google_place_id
    patch post_url(saved), params: { post: { google_place_id: "", latitude: "", longitude: "" } }
    assert_response :unprocessable_entity
    assert_equal "osaka", saved.reload.google_place_id
  end

  test "exchange offers save without location and information requires it again" do
    attributes = post_attributes.except(:location, :google_place_id, :latitude, :longitude)
    post posts_url, params: { post: attributes.merge(kind: "exchange_offer", wanted_item: "青色") }
    assert_redirected_to offers_posts_url
    saved = Post.last
    assert_equal "", saved.location
    assert_nil saved.latitude
    get edit_post_url(saved)
    assert_select "input[name='post[location]']", count: 0
    assert_select "[data-controller='place-picker']", count: 0
    get post_url(saved)
    assert_select "a[href*='www.google.com/maps/search/']", count: 0
    patch post_url(saved), params: { post: { kind: "information" } }
    assert_response :unprocessable_entity
    assert_predicate saved.reload, :exchange_offer?
  end

  private

  def post_attributes
    {
      category_id: @category.id, body: "シールの販売場所", location: "東京駅 / 東京都千代田区丸の内1丁目9番1号",
      google_place_id: "place-tokyo-station", latitude: 35.681236, longitude: 139.767125,
      image: fixture_file_upload(Rails.root.join("app/assets/images/no_image.svg"), "image/svg+xml")
    }
  end
end
