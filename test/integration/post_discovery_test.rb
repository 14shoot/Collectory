require "test_helper"
require_relative "../support/collection_records"

class PostDiscoveryTest < ActionDispatch::IntegrationTest
  include Devise::Test::IntegrationHelpers
  include CollectionRecords
  self.fixture_table_names = []

  setup do
    @viewer = create_user("viewer")
    @author = create_user("author")
    @category = Category.create!(name: "シール")
    @other_category = Category.create!(name: "ガチャ")
    sign_in @viewer
  end

  test "ranking orders by favorites and excludes drafts" do
    older = create_post(@author, created_at: 2.days.ago)
    newer = create_post(@author)
    draft = create_post(@author, status: :draft)
    @viewer.favorites.create!(post: older)
    @viewer.favorites.create!(post: draft)
    get ranking_posts_url
    assert_response :success
    assert_select ".post-index-link" do |links|
      assert_equal [ post_path(older), post_path(newer) ], links.map { |link| link["href"] }
    end
    assert_includes response.body, "1位"
  end

  test "recommendations use posted and liked categories and exclude own liked and draft posts" do
    create_post(@viewer)
    candidate = create_post(@author)
    liked = create_post(@author, category: @other_category)
    liked_candidate = create_post(@author, category: @other_category)
    @viewer.favorites.create!(post: liked)
    create_post(@author, category: Category.create!(name: "その他"))
    create_post(@author, status: :draft)
    get recommended_posts_url
    assert_response :success
    assert_select ".post-index-link" do |links|
      assert_equal [ post_path(candidate), post_path(liked_candidate) ].sort, links.map { |link| link["href"] }.sort
    end
  end

  test "recommendations without history fall back to public posts" do
    candidate = create_post(@author)
    create_post(@author, status: :draft)
    get recommended_posts_url
    assert_select ".post-index-link" do |links|
      assert_equal [ post_path(candidate) ], links.map { |link| link["href"] }
    end
  end

  test "location category keyword and kind filters combine" do
    match = create_post(@author, body: "交換募集", kind: :exchange_offer, offered_item: "シールA", wanted_item: "シールB", location: "東京駅の店")
    create_post(@author, body: "シールB", location: "大阪")
    create_post(@author, body: "シールB", location: "東京駅の店")
    get offers_posts_url, params: { search: "シールB", category_id: @category.id }
    assert_response :success
    assert_select ".post-index-link" do |links|
      assert_equal [ post_path(match) ], links.map { |link| link["href"] }
    end
  end

  test "sales and exchange listings have separate posts and entry points" do
    sale = create_post(@author)
    offer = create_post(@author, kind: :exchange_offer, offered_item: "A", wanted_item: "B")
    get posts_url
    assert_select "h1", text: "販売場所を探す"
    assert_select ".post-index-link[href='#{post_path(sale)}']"
    assert_select ".post-index-link[href='#{post_path(offer)}']", count: 0
    assert_select "a[href='#{ranking_posts_path}']", count: 0
    get offers_posts_url
    assert_select "h1", text: "交換募集"
    assert_select ".post-index-link[href='#{post_path(offer)}']"
    assert_select ".post-index-link[href='#{post_path(sale)}']", count: 0
    assert_select "input[name='location']", count: 0
    get new_post_url, params: { kind: "exchange_offer" }
    assert_select "h1", text: "交換を募集する"
    assert_select "input[name='post[kind]'][value='exchange_offer']"
    assert_select "input[name='post[wanted_item]']"
    assert_select "input[name='post[location]']", count: 0
  end

  test "home introduces sales discovery and personal tools remain accessible" do
    get user_url(@viewer)
    assert_select "nav[aria-label='自分の活動'] a[href='#{rooms_path}']"
    assert_select "nav[aria-label='自分の活動'] a[href='#{exchanges_path}']"
    get root_url
    assert_redirected_to posts_url
    sign_out @viewer
    get root_url
    assert_response :success
    assert_includes response.body, "販売場所を探そう"
    get offers_posts_url
    assert_redirected_to new_user_session_url
  end

  test "empty results are explained and discovery pages paginate" do
    get recommended_posts_url
    assert_includes response.body, "条件に合う投稿はありません"
    13.times { create_post(@author) }
    get ranking_posts_url, params: { page: 2 }
    assert_select ".post-index-link", count: 1
    assert_includes response.body, "13位"
  end

  test "exchange offer uses product name and requires wanted item" do
    get new_post_url
    assert_select "input[type='radio'][name='post[kind]']", count: 0
    assert_select "input[name='post[kind]'][value='information']"
    assert_select "input[name='post[offered_item]']", count: 0
    assert_select "input[name='post[wanted_item]']", count: 0
    assert_no_difference "Post.count" do
      post posts_url, params: { post: { category_id: @category.id, body: "交換募集", location: "東京", google_place_id: "test-place", latitude: 35.68, longitude: 139.76, kind: "exchange_offer",
        image: fixture_file_upload(Rails.root.join("app/assets/images/no_image.svg"), "image/svg+xml") } }
    end
    assert_response :unprocessable_entity
    assert_difference "Post.count", 1 do
      post posts_url, params: { post: { category_id: @category.id, body: "交換募集", location: "東京", google_place_id: "test-place", latitude: 35.68, longitude: 139.76, kind: "exchange_offer", wanted_item: "B",
        image: fixture_file_upload(Rails.root.join("app/assets/images/no_image.svg"), "image/svg+xml") } }
    end
    assert_redirected_to offers_posts_url
    assert_predicate Post.last, :exchange_offer?
    assert_equal "交換募集", Post.last.offered_item

    get edit_post_url(Post.last)
    assert_select "input[name='post[kind]'][value='exchange_offer']"
    assert_select "[data-post-kind-target='exchangeFields'][hidden]", count: 0
    assert_select "input[name='post[wanted_item]'][required]"
  end
  test "changing kind clears exchange fields and product edits update offered item" do
    record = create_post(@viewer)
    patch post_url(record), params: { post: { kind: "exchange_offer", body: "シールA", wanted_item: "シールB" } }
    assert_redirected_to post_url(record)
    assert_equal "シールA", record.reload.offered_item

    name = "あ" * 195
    patch post_url(record), params: { post: { body: name, offered_item: "別の商品" } }
    assert_redirected_to post_url(record)
    assert_equal name, record.reload.offered_item

    patch post_url(record), params: { post: { kind: "information", wanted_item: "古い希望", location: "東京駅", google_place_id: "tokyo", latitude: 35.68, longitude: 139.76 } }
    assert_redirected_to post_url(record)
    assert_nil record.reload.offered_item
    assert_nil record.wanted_item
  end

  test "search treats percent underscore and escape character as literal text" do
    matching = create_post(@author, body: "100%_限定!", location: "店_100%!")
    create_post(@author, body: "100限定", location: "店100")
    get posts_url, params: { search: "%_", location: "_100%!" }
    assert_response :success
    assert_select ".post-index-link" do |links|
      assert_equal [ post_path(matching) ], links.map { |link| link["href"] }
    end
  end

  test "discovery pages require login" do
    sign_out @viewer
    get ranking_posts_url
    assert_redirected_to new_user_session_url
    get recommended_posts_url
    assert_redirected_to new_user_session_url
  end

end
