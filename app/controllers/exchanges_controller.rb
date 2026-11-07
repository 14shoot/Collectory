class ExchangesController < ApplicationController
  before_action :set_exchange, only: [ :show, :update, :conversation ]

  def index
    visible = Exchange.involving(current_user).where(post_id: Post.visible_to(current_user).select(:id))
    groups = {
      "action" => visible.needing_action(current_user),
      "ongoing" => visible.waiting_for_partner(current_user),
      "finished" => visible.finished_for(current_user)
    }
    @tab = groups.key?(params[:tab]) ? params[:tab] : "action"
    @tab_counts = groups.transform_values(&:count)
    @exchanges = groups.fetch(@tab).includes(:post, :owner, :requester)
      .order(updated_at: :desc, id: :desc).page(params[:page]).per(12)
  end

  def create
    post = Post.published.find(params[:post_id])
    exchange = Exchange.request!(post, current_user, params.require(:exchange).permit(:proposal)[:proposal])
    redirect_to exchange_path(exchange), notice: "交換を申請しました"
  rescue ActiveRecord::RecordInvalid => error
    redirect_to post_path(post), alert: error.record.errors.full_messages.to_sentence
  rescue ActiveRecord::RecordNotUnique
    redirect_to post_path(post), alert: "この募集には申請済みです"
  end

  def show
    @review = Review.new
  end

  def update
    @exchange.transition!(current_user, params[:transition])
    redirect_to exchange_path(@exchange), notice: "交換の状態を更新しました"
  rescue ActiveRecord::RecordInvalid => error
    redirect_to exchange_path(@exchange), alert: error.record.errors.full_messages.to_sentence
  end

  def conversation
    partner = @exchange.partner_for(current_user)
    room = Room.find_or_create_between!(current_user, partner)
    redirect_to room_path(room)
  end

  private

  def set_exchange
    @exchange = Exchange.involving(current_user).where(post_id: Post.visible_to(current_user).select(:id)).find(params[:id])
  end
end
