env "FEATURE"

feature :annual do |user: nil, blog: nil|
  (user || blog&.user)&.features&.include?("annual")
end

feature :sharing do |user: nil, blog: nil|
  (user || blog&.user)&.features&.include?("sharing")
end
