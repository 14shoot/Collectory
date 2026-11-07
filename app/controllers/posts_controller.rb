class PostsController < ApplicationController
  before_action :authenticate_user!
  before_action :set_owned_post, only: [ :edit, :update, :destroy ]
  before_action :set_categories, only: [ :new, :create, :edit, :update ]

  def new
    @post = Post.new(kind: params[:kind] == "exchange_offer" ? :exchange_offer : :information)
  end

  def create
    @post = Post.new(post_params)
    @post.user = current_user

    if @post.save
      redirect_to(@post.draft? ? drafts_posts_path : (@post.exchange_offer? ? offers_posts_path : posts_path))
    else
      render :new, status: :unprocessable_entity
    end
  end

  def index
    if params[:kind] == "exchange_offer"
      redirect_to offers_posts_path(params.permit(:search, :category_id, :page).to_h)
      return
    end
    @listing_title = "販売場所を探す"
    @posts = filtered_posts(Post.published.information).order(created_at: :desc).page(params[:page]).per(12)
  end

  def offers
    @exchange_listing = true
    @listing_title = "交換募集"
    @listing_description = "ダブったものや譲れるものを投稿して、交換相手を探せます。"
    @posts = filtered_posts(Post.published.exchange_offer).order(created_at: :desc).page(params[:page]).per(12)
    render :index
  end

  def ranking
    @listing_title = "人気ランキング"
    @listing_description = "公開投稿を累計いいね数の多い順に表示します。同数の場合は新しい投稿が先です。"
    @posts = filtered_posts.popular.page(params[:page]).per(12)
    render :index
  end

  def recommended
    @listing_title = "あなたへのおすすめ"
    @listing_description = "公開した投稿・いいねした投稿と同じカテゴリーから紹介します。履歴がない場合は新着投稿を表示します。"
    @posts = filtered_posts(Post.recommended_for(current_user)).order(created_at: :desc).page(params[:page]).per(12)
    render :index
  end

  def show
    @post = Post.visible_to(current_user).find(params[:id])

    @comment = Comment.new
    @comments = @post.comments.order(created_at: :asc).page(params[:page])
  end

  def edit
  end

  def update
    if @post.with_lock { @post.update(post_params) }
      if @post.draft?
        redirect_to drafts_posts_path
      else
        redirect_to post_path(@post)
      end
    else
      @categories = Category.all
      render :edit, status: :unprocessable_entity
    end
  end

  def destroy
    if @post.with_lock { @post.destroy }
      redirect_to(@post.exchange_offer? ? offers_posts_path : posts_path)
    else
      redirect_to post_path(@post), alert: @post.errors.full_messages.to_sentence
    end
  end

  def drafts
    @posts = current_user.posts.draft.order(updated_at: :desc)
  end

  private

  def filtered_posts(scope = Post.published)
    if params[:search].present?
      term = "%#{Post.sanitize_sql_like(params[:search], "!")}%"
      scope = scope.where("body LIKE :term ESCAPE '!' OR offered_item LIKE :term ESCAPE '!' OR wanted_item LIKE :term ESCAPE '!'", term: term)
    end
    scope = scope.where("location LIKE ? ESCAPE '!'", "%#{Post.sanitize_sql_like(params[:location], "!")}%") if params[:location].present? && !@exchange_listing
    scope = scope.where(category_id: params[:category_id]) if params[:category_id].present?
    scope = scope.where(kind: params[:kind]) if Post.kinds.key?(params[:kind]) && !%w[index offers].include?(action_name)
    scope
  end

  def set_owned_post
    @post = current_user.posts.find(params[:id])
  end

  def set_categories
    @categories = Category.order(:id)
  end

  def post_params
    attributes = params.require(:post).permit(
      :category_id,
      :body,
      :memo,
      :location,
      :google_place_id,
      :latitude,
      :longitude,
      :image,
      :status,
      :kind,
      :wanted_item
    )
    kind = attributes[:kind] || @post&.kind || "information"
    if kind == "exchange_offer"
      attributes[:offered_item] = attributes[:body] || @post&.body
      attributes[:location] = ""
      attributes[:google_place_id] = nil
      attributes[:latitude] = nil
      attributes[:longitude] = nil
    elsif kind == "information"
      attributes[:offered_item] = nil
      attributes[:wanted_item] = nil
    end
    attributes
  end

end
