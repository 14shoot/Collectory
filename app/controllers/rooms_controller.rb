class RoomsController < ApplicationController
    before_action :authenticate_user!
  
    def index
      @rooms = current_user.rooms.includes(:users, :messages)
                           .order(updated_at: :desc)
      @trading_partner_ids = Exchange.involving(current_user).accepted
        .where(post_id: Post.visible_to(current_user).select(:id))
        .pluck(:owner_id, :requester_id).flatten.uniq - [current_user.id]
    end
  
    def create
      user = User.find(params[:user_id])
  
      unless user != current_user && current_user.following?(user)
        redirect_to user_path(user), alert: "DMを始めるには相手をフォローしてください。自分自身には送れません。"
        return
      end

      room = Room.find_or_create_between!(current_user, user)

      redirect_to room_path(room)
    end
  
    def show
      @room = current_user.rooms.find(params[:id])
      @messages = @room.messages.order(created_at: :asc)
      @message = Message.new
    end
  end
