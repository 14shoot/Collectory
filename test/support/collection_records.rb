module CollectionRecords
  def create_user(label)
    User.create!(name: label, email: "#{label}@example.com", password: "password123")
  end

  def create_post(user, **attributes)
    user.posts.create!({
      category: @category, body: "コレクション", location: "東京都", google_place_id: "test-place", latitude: 35.68, longitude: 139.76,
      image: fixture_file_upload(Rails.root.join("app/assets/images/no_image.svg"), "image/svg+xml")
    }.merge(attributes))
  end
end
