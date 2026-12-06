class UsersController < ApplicationController
  before_action :set_owned_user, only: [ :edit, :update ]

  def index
    @users = User.page(params[:page]).per(5).reverse_order
  end

  def show
    @user = User.find(params[:id])
    @received_favorites_count = Favorite.where(post_id: @user.posts.select(:id)).count
    @posts = @user.posts
    @posts = @posts.published unless @user == current_user
    @posts = @posts.includes(:favorites, :comments, image_attachment: :blob).order(created_at: :desc, id: :desc).page(params[:page]).per(8)
    @reviews = @user.received_reviews.includes(:reviewer).order(created_at: :desc).page(params[:reviews_page]).per(5)
    @following_users = @user.following_user
    @follower_users = @user.follower_user
  end

  def edit
  end

  def update
    @user.update(user_params)
    redirect_to user_path(@user.id)
  end

  def follows
    @user = User.find(params[:id])
    @users = @user.following_user.page(params[:page]).per(3).reverse_order
  end
  
  def followers
    @user = User.find(params[:id])
    @users = @user.follower_user.page(params[:page]).per(3).reverse_order
  end
  
  private

  def set_owned_user
    @user = User.where(id: current_user.id).find(params[:id])
  end

  def user_params
    params.require(:user).permit(:name, :email, :profile, :profile_image)
  end
end
