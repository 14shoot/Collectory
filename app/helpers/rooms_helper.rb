module RoomsHelper
  def exchanges_with_partner(partner)
    return Exchange.none unless partner
    Exchange.where(owner: current_user, requester: partner)
      .or(Exchange.where(owner: partner, requester: current_user))
      .where(post_id: Post.visible_to(current_user).select(:id))
      .includes(:post).order(updated_at: :desc)
  end
end
