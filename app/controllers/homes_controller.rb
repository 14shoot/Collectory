class HomesController < ApplicationController
    skip_before_action :authenticate_user!, only: :top
    def top
        if user_signed_in?
            redirect_to posts_path
        end
    end
end
