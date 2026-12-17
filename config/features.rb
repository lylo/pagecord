env "FEATURE"

feature :syndication do |user: nil, blog: nil|
  (user || blog&.user)&.features&.include?("syndication")
end
