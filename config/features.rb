env "FEATURE"

feature :annual do |user: nil, blog: nil|
  (user || blog&.user)&.features&.include?("annual")
end

feature :syndication do |user: nil, blog: nil|
  (user || blog&.user)&.features&.include?("syndication")
end
