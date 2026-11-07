class CommentsController < ApplicationController
    def create
        post = Post.visible_to(current_user).find(params[:post_id])
        @comment = current_user.comments.new(comment_params)
        @comment.post_id = post.id
        if @comment.save
            redirect_to post_path(post)
        else
            @post = post
            @comments = @post.comments.page(params[:page]).per(7).reverse_order
            render 'posts/show', status: :unprocessable_entity
        end
    end

    def destroy
        post = Post.visible_to(current_user).find(params[:post_id])
        current_user.comments.where(post_id: post.id).find(params[:id]).destroy
        redirect_to post_path(params[:post_id])
    end

    private
    def comment_params
        params.require(:comment).permit(:comment)
    end
end
