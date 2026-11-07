class MessagesController < ApplicationController
    before_action :authenticate_user!

    def create
        @room = current_user.rooms.find(params.require(:message)[:room_id])
        @message = @room.messages.build(message_params)
        @message.user = current_user

        if @message.save
            redirect_to room_path(@room)
        else
            @messages = @room.messages.order(created_at: :asc)
            render "rooms/show", status: :unprocessable_entity
        end
    end

    private

    def message_params
        params.require(:message).permit(:content)
    end
end
