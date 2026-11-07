require "test_helper"
require_relative "../support/collection_records"

class ExchangeFlowTest < ActionDispatch::IntegrationTest
  include Devise::Test::IntegrationHelpers
  include CollectionRecords
  self.fixture_table_names = []

  setup do
    @owner = create_user("owner")
    @requester = create_user("requester")
    @outsider = create_user("outsider")
    @category = Category.create!(name: "シール")
    @post = create_post(@owner, kind: :exchange_offer, offered_item: "シールA", wanted_item: "シールB")
  end

  test "requester can reapply after own cancellation with fresh confirmation state" do
    exchange = Exchange.request!(@post, @requester, "最初の申請")
    exchange.transition!(@owner, "accept")
    exchange.transition!(@owner, "confirm")
    sign_in @requester
    patch exchange_url(exchange), params: { transition: "cancel" }
    assert_equal @requester.id, exchange.reload.cancelled_by_id
    get exchange_url(exchange)
    assert_select "a[href='#{post_path(@post, anchor: "exchange-application")}']", text: "もう一度申請する"
    get post_url(@post)
    assert_select "form[action='#{post_exchanges_path(@post)}'] input[value='再申請の内容を確認']"
    assert_no_difference "Exchange.count" do
      post post_exchanges_url(@post), params: { exchange: { proposal: "新しい申請" } }
    end
    assert_redirected_to exchange_url(exchange)
    assert_predicate exchange.reload, :pending?
    assert_equal "新しい申請", exchange.proposal
    assert_nil exchange.owner_confirmed_at
    assert_nil exchange.requester_confirmed_at
    assert_nil exchange.cancelled_by_id
    post post_exchanges_url(@post), params: { exchange: { proposal: "重複" } }
    assert_redirected_to post_url(@post)
    assert_equal "新しい申請", exchange.reload.proposal
  end

  test "invalid reapplication preserves cancellation and proposal" do
    exchange = Exchange.request!(@post, @requester, "元の申請")
    exchange.transition!(@requester, "cancel")
    assert_raises(ActiveRecord::RecordInvalid) { Exchange.request!(@post, @requester, "") }
    assert_predicate exchange.reload, :cancelled?
    assert_equal @requester.id, exchange.cancelled_by_id
    assert_equal "元の申請", exchange.proposal
  end

  test "owner cancellation rejection and legacy cancellation cannot be reopened" do
    exchange = Exchange.request!(@post, @requester, "申請")
    exchange.transition!(@owner, "cancel")
    assert_raises(ActiveRecord::RecordInvalid) { Exchange.request!(@post, @requester, "再申請") }
    exchange.update!(cancelled_by: nil)
    assert_raises(ActiveRecord::RecordInvalid) { Exchange.request!(@post, @requester, "再申請") }
    exchange.update!(status: :rejected)
    assert_raises(ActiveRecord::RecordInvalid) { Exchange.request!(@post, @requester, "再申請") }
    sign_in @requester
    get post_url(@post)
    assert_select "form[action='#{post_exchanges_path(@post)}']", count: 0
  end

  test "own cancellation cannot be reopened after another exchange is accepted" do
    exchange = Exchange.request!(@post, @requester, "申請")
    exchange.transition!(@requester, "cancel")
    other = Exchange.request!(@post, @outsider, "別の申請")
    other.transition!(@owner, "accept")
    assert_not exchange.reapplicable_by?(@requester)
    assert_raises(ActiveRecord::RecordInvalid) { Exchange.request!(@post, @requester, "再申請") }
    assert_predicate exchange.reload, :cancelled?
  end

  test "next steps follow participant role and DM links only mutual exchanges" do
    exchange = Exchange.request!(@post, @requester, "相談したいです")
    unrelated_post = create_post(@outsider, kind: :exchange_offer, offered_item: "別の商品", wanted_item: "B")
    unrelated = Exchange.request!(unrelated_post, @requester, "別の相談")
    sign_in @requester
    get exchange_url(exchange)
    assert_includes response.body, "相手の承認を待っています。"
    post conversation_exchange_url(exchange)
    follow_redirect!
    assert_includes response.body, "ownerさんとのDM"
    assert_select "a[href='#{exchange_path(exchange)}']"
    assert_select "a[href='#{exchange_path(unrelated)}']", count: 0
    sign_out @requester
    sign_in @owner
    get exchange_url(exchange)
    assert_includes response.body, "申請が届いています。"
    exchange.transition!(@owner, "accept")
    exchange.transition!(@owner, "confirm")
    get exchange_url(exchange)
    assert_includes response.body, "相手の完了確認を待っています。"
    assert_select "input[name='transition'][value='confirm']", count: 0
  end

  test "exchange tabs classify actions waiting and finished from each participants perspective" do
    exchange = Exchange.request!(@post, @requester, "申請")
    sign_in @owner
    get exchanges_url
    assert_select "nav[aria-label='交換の分類'] a[aria-current='page']", text: /対応が必要/
    assert_select "article a[href='#{exchange_path(exchange)}']"
    sign_in @requester
    get exchanges_url
    assert_select "article", count: 0
    get exchanges_url, params: { tab: "ongoing" }
    assert_select "article a[href='#{exchange_path(exchange)}']"

    exchange.transition!(@owner, "accept")
    get exchanges_url
    assert_select "article a[href='#{exchange_path(exchange)}']"
    exchange.transition!(@requester, "confirm")
    get exchanges_url
    assert_select "article", count: 0
    get exchanges_url, params: { tab: "ongoing" }
    assert_select "article a[href='#{exchange_path(exchange)}']"

    exchange.transition!(@owner, "confirm")
    get exchanges_url
    assert_select "article a", text: "評価する →"
    exchange.reviews.create!(reviewer: @requester, recipient: @owner, score: 5)
    get exchanges_url
    assert_select "article", count: 0
    get exchanges_url, params: { tab: "finished" }
    assert_select "article a[href='#{exchange_path(exchange)}']"
    sign_in @owner
    get exchanges_url, params: { tab: "invalid" }
    assert_select "article a", text: "評価する →"
    sign_in @outsider
    %w[action ongoing finished].each do |tab|
      get exchanges_url, params: { tab: tab }
      assert_select "article", count: 0
      assert_select "nav[aria-label='交換の分類'] .badge", text: "0", count: 3
    end
  end

  test "cancelled and rejected requests are finished even when reapplication is available" do
    exchange = Exchange.request!(@post, @requester, "申請")
    exchange.transition!(@requester, "cancel")
    assert_includes Exchange.finished_for(@requester), exchange
    assert_not_includes Exchange.needing_action(@requester), exchange
    exchange.update!(status: :rejected)
    assert_includes Exchange.finished_for(@requester), exchange
  end

  test "DM marks only accepted exchanges and exposes their details" do
    exchange = Exchange.request!(@post, @requester, "交換希望")
    room = Room.find_or_create_between!(@owner, @requester)
    sign_in @requester
    get rooms_url
    assert_select "a[href='#{room_path(room)}'] .badge", count: 0
    exchange.transition!(@owner, "accept")
    [@owner, @requester].each do |user|
      sign_in user
      get rooms_url
      assert_select "a[href='#{room_path(room)}'] .badge", text: "交換中"
      get room_url(room)
      assert_select "section[aria-label='交換中の商品'] a[href='#{exchange_path(exchange)}']"
    end
    exchange.transition!(@requester, "confirm")
    get rooms_url
    assert_select "a[href='#{room_path(room)}'] .badge", text: "交換中"
    exchange.transition!(@owner, "confirm")
    get rooms_url
    assert_select "a[href='#{room_path(room)}'] .badge", count: 0
    get room_url(room)
    assert_select "section[aria-label='交換中の商品']", count: 0
    assert_select "details a[href='#{exchange_path(exchange)}']"
  end

  test "complete exchange from request through mutual confirmation and reviews" do
    sign_in @requester
    get post_url(@post)
    assert_response :success
    assert_select "form[action='#{post_exchanges_path(@post)}']"
    assert_difference "Exchange.count", 1 do
      post post_exchanges_url(@post), params: { exchange: { proposal: "Bを持っています", owner_id: @outsider.id } }
    end
    exchange = Exchange.last
    assert_equal @owner, exchange.owner
    assert_equal @requester, exchange.requester
    assert_redirected_to exchange_url(exchange)
    get exchange_url(exchange)
    assert_response :success
    post conversation_exchange_url(exchange)
    room = Room.last
    assert_redirected_to room_url(room)
    assert_equal [ @owner.id, @requester.id ].sort, room.users.pluck(:id).sort
    assert_no_difference "Room.count" do
      post conversation_exchange_url(exchange)
    end
    sign_out @requester
    sign_in @owner
    get exchanges_url
    assert_select "a[href='#{exchange_path(exchange)}']"
    patch exchange_url(exchange), params: { transition: "accept" }
    assert_predicate exchange.reload, :accepted?
    patch exchange_url(exchange), params: { transition: "confirm" }
    assert_predicate exchange.reload, :accepted?
    assert_not_nil exchange.owner_confirmed_at
    sign_out @owner
    sign_in @requester
    patch exchange_url(exchange), params: { transition: "confirm" }
    assert_predicate exchange.reload, :completed?
    get exchange_url(exchange)
    assert_select "form[action='#{exchange_reviews_path(exchange)}']"
    assert_select "a[href='#{user_path(@owner, anchor: "reviews")}']", text: "相手の取引評価を見る"
    assert_select "a[href='#{user_path(@requester, anchor: "reviews")}']", text: "自分が受けた評価を見る"
    assert_difference "Review.count", 1 do
      post exchange_reviews_url(exchange), params: { review: { score: 5, comment: "丁寧でした", recipient_id: @outsider.id } }
    end
    assert_redirected_to exchange_url(exchange)
    assert_equal @owner, Review.last.recipient
    sign_out @requester
    sign_in @owner
    assert_difference "Review.count", 1 do
      post exchange_reviews_url(exchange), params: { review: { score: 4, comment: "ありがとうございました" } }
    end
    get user_url(@owner)
    assert_response :success
    assert_select "section#reviews", text: /丁寧でした/
    assert_includes response.body, "5.0 / 5"
  end

  test "only owner can accept and only one applicant is accepted" do
    exchange = Exchange.request!(@post, @requester, "Bです")
    other = Exchange.request!(@post, @outsider, "Bあります")
    sign_in @requester
    patch exchange_url(exchange), params: { transition: "accept" }
    assert_response :not_found
    assert_predicate exchange.reload, :pending?
    sign_in @owner
    patch exchange_url(exchange), params: { transition: "accept" }
    assert_predicate exchange.reload, :accepted?
    assert_predicate other.reload, :rejected?
    patch exchange_url(other), params: { transition: "accept" }
    assert_predicate other.reload, :rejected?
    assert_equal 1, @post.exchanges.committed.count
  end

  test "third parties cannot read change review or join an exchange" do
    exchange = Exchange.request!(@post, @requester, "Bです")
    sign_in @outsider
    get exchanges_url
    assert_select "a[href='#{exchange_path(exchange)}']", count: 0
    get exchange_url(exchange)
    assert_response :not_found
    sign_in @outsider
    patch exchange_url(exchange), params: { transition: "cancel" }
    assert_response :not_found
    assert_predicate exchange.reload, :pending?
    sign_in @outsider
    assert_no_difference "Room.count" do
      post conversation_exchange_url(exchange)
    end
    assert_response :not_found
    sign_in @outsider
    assert_no_difference "Review.count" do
      post exchange_reviews_url(exchange), params: { review: { score: 5 } }
    end
    assert_response :not_found
  end

  test "self duplicate draft information and blank requests are rejected" do
    sign_in @owner
    assert_no_difference "Exchange.count" do
      post post_exchanges_url(@post), params: { exchange: { proposal: "自分" } }
    end
    sign_out @owner
    sign_in @requester
    assert_no_difference "Exchange.count" do
      post post_exchanges_url(@post), params: { exchange: { proposal: " " } }
    end
    Exchange.request!(@post, @requester, "Bです")
    assert_no_difference "Exchange.count" do
      post post_exchanges_url(@post), params: { exchange: { proposal: "もう一度" } }
    end
    info = create_post(@owner)
    assert_no_difference "Exchange.count" do
      post post_exchanges_url(info), params: { exchange: { proposal: "Bです" } }
    end
    draft = create_post(@owner, kind: :exchange_offer, offered_item: "A", wanted_item: "B", status: :draft)
    assert_no_difference "Exchange.count" do
      post post_exchanges_url(draft), params: { exchange: { proposal: "Bです" } }
    end
    assert_response :not_found
  end

  test "ratings require both confirmations valid score and one review per participant" do
    exchange = Exchange.request!(@post, @requester, "Bです")
    exchange.transition!(@owner, "accept")
    exchange.transition!(@owner, "confirm")
    sign_in @requester
    assert_no_difference "Review.count" do
      post exchange_reviews_url(exchange), params: { review: { score: 5 } }
    end
    assert_response :unprocessable_entity
    exchange.transition!(@requester, "confirm")
    [ 0, 6, "1.5", "", "five" ].each do |score|
      assert_no_difference "Review.count" do
        post exchange_reviews_url(exchange), params: { review: { score: score } }
      end
      assert_response :unprocessable_entity
    end
    post exchange_reviews_url(exchange), params: { review: { score: 5 } }
    assert_difference "Review.count", 0 do
      post exchange_reviews_url(exchange), params: { review: { score: 1 } }
    end
    assert_response :unprocessable_entity
  end

  test "accepted and completed posts cannot be changed or deleted" do
    exchange = Exchange.request!(@post, @requester, "Bです")
    exchange.transition!(@owner, "accept")
    sign_in @owner
    patch post_url(@post), params: { post: { wanted_item: "C", status: "draft" } }
    assert_response :unprocessable_entity
    assert_equal "シールB", @post.reload.wanted_item
    assert_predicate @post, :published?
    assert_no_difference "Post.count" do
      delete post_url(@post)
    end
    assert_redirected_to post_url(@post)
    exchange.transition!(@owner, "confirm")
    exchange.transition!(@requester, "confirm")
    assert_no_difference "Post.count" do
      delete post_url(@post)
    end
    assert_not @post.update(body: "変更")
  end

  test "participants can cancel before completion and rejected requests cannot complete" do
    exchange = Exchange.request!(@post, @requester, "Bです")
    exchange.transition!(@owner, "accept")
    sign_in @requester
    patch exchange_url(exchange), params: { transition: "cancel" }
    assert_predicate exchange.reload, :cancelled?
    assert_predicate @post.reload, :accepting_exchanges?
    patch exchange_url(exchange), params: { transition: "confirm" }
    assert_predicate exchange.reload, :cancelled?
    other = Exchange.request!(@post, @outsider, "Bです")
    sign_out @requester
    sign_in @owner
    patch exchange_url(other), params: { transition: "reject" }
    assert_predicate other.reload, :rejected?
  end

  test "hidden pending post is not exposed through exchange pages" do
    exchange = Exchange.request!(@post, @requester, "Bです")
    @post.update!(status: :draft)
    sign_in @requester
    get exchanges_url
    assert_select "a[href='#{exchange_path(exchange)}']", count: 0
    get exchange_url(exchange)
    assert_response :not_found
  end

  test "guest cannot access exchange pages or apply" do
    exchange = Exchange.request!(@post, @requester, "Bです")
    get exchange_url(exchange)
    assert_redirected_to new_user_session_url
    assert_no_difference "Exchange.count" do
      post post_exchanges_url(@post), params: { exchange: { proposal: "Bです" } }
    end
    assert_redirected_to new_user_session_url
  end
  test "accepted offers refuse new applicants and completed exchanges cannot be cancelled" do
    exchange = Exchange.request!(@post, @requester, "Bです")
    exchange.transition!(@owner, "accept")
    sign_in @outsider
    assert_no_difference "Exchange.count" do
      post post_exchanges_url(@post), params: { exchange: { proposal: "Bです" } }
    end
    assert_redirected_to post_url(@post)
    exchange.transition!(@owner, "confirm")
    exchange.transition!(@requester, "confirm")
    sign_out @outsider
    sign_in @requester
    patch exchange_url(exchange), params: { transition: "cancel" }
    assert_predicate exchange.reload, :completed?
  end

  test "reviews enforce participant identity and comment length at the model boundary" do
    exchange = Exchange.request!(@post, @requester, "Bです")
    exchange.transition!(@owner, "accept")
    exchange.transition!(@owner, "confirm")
    exchange.transition!(@requester, "confirm")
    assert_not Review.new(exchange: exchange, reviewer: @owner, recipient: @owner, score: 5).valid?
    assert_not Review.new(exchange: exchange, reviewer: @outsider, recipient: @owner, score: 5).valid?
    assert_not Review.new(exchange: exchange, reviewer: @requester, recipient: @owner, score: 5, comment: "あ" * 301).valid?
  end

end
