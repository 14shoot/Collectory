class ReviewsController < ApplicationController
  def create
    @exchange = Exchange.involving(current_user).find(params[:exchange_id])
    @review = @exchange.reviews.build(params.require(:review).permit(:score, :comment))
    @review.reviewer = current_user
    @review.recipient = @exchange.partner_for(current_user)
    if @review.save
      redirect_to exchange_path(@exchange), notice: "評価を登録しました"
    else
      render "exchanges/show", status: :unprocessable_entity
    end
  rescue ActiveRecord::RecordNotUnique
    redirect_to exchange_path(@exchange), alert: "この交換は評価済みです"
  end
end
