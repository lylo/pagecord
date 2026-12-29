env "FEATURE"

feature :annual do |user: nil, blog: nil|
  (user || blog&.user)&.features&.include?("annual")
end

feature :notes do |user: nil, blog: nil|
  (user || blog&.user)&.features&.include?("notes")
end
