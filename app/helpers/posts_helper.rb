module PostsHelper
  def google_maps_api_key
    ENV["GOOGLE_MAPS_API_KEY"].presence || Rails.application.credentials.dig(:google_maps, :api_key)
  end

  def google_maps_place_url(post)
    query = { api: 1, query: post.location }
    query[:query_place_id] = post.google_place_id if post.google_place_id.present?
    "https://www.google.com/maps/search/?#{query.to_query}"
  end
end
