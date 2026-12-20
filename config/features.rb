env "FEATURE"

feature :annual do |user: nil, blog: nil|
  (user || blog&.user)&.features&.include?("annual")
end

feature :snippets do |user: nil, blog: nil|
  (user || blog&.user)&.features&.include?("snippets")
end
