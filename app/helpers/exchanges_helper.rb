module ExchangesHelper
  def exchange_status_label(exchange)
    { "pending" => "申請中", "accepted" => "交換中", "completed" => "交換完了", "rejected" => "見送り", "cancelled" => "キャンセル" }.fetch(exchange.status)
  end
  def exchange_list_action_label(exchange, user)
    return "申請を確認 →" if exchange.pending? && exchange.owner_id == user.id
    if exchange.accepted?
      confirmed = exchange.owner_id == user.id ? exchange.owner_confirmed_at : exchange.requester_confirmed_at
      return "受け渡し・完了確認へ →" unless confirmed
    end
    return "評価する →" if exchange.completed? && !exchange.reviews.exists?(reviewer: user)
    "詳細を確認 →"
  end

  def exchange_next_step(exchange, user)
    case exchange.status
    when "pending"
      exchange.owner_id == user.id ? "申請が届いています。内容を確認し、承認または見送りを選んでください。" : "相手の承認を待っています。"
    when "accepted"
      confirmed = exchange.owner_id == user.id ? exchange.owner_confirmed_at : exchange.requester_confirmed_at
      confirmed ? "相手の完了確認を待っています。" : "DMで受け渡しを相談してください。受け渡し後に完了を確認してください。"
    when "completed"
      exchange.reviews.exists?(reviewer: user) ? "評価済みです。この交換は完了しました。" : "交換が完了しました。相手を評価してください。"
    when "rejected"
      "この申請は見送りになりました。"
    when "cancelled"
      exchange.reapplicable_by?(user) ? "キャンセル済みです。内容を入力し直して再申請できます。" : "この交換はキャンセルされました。"
    end
  end
end
