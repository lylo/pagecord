# Slug => template. Shared by config/routes.rb and Public::PagesController, and
# defined here so drawing the routes doesn't autoload ActionController.
MARKETING_PAGES = %w[
  terms privacy ai faq brand
  minimalist-blogging indie-blogging-platform simple-newsletter wordpress-alternative blogger-alternative features principles
].index_with { |slug| slug.tr("-", "_") }.freeze
