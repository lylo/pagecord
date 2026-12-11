# Add app/assets/fonts as a root path so @font-face rules can reference
# fonts as e.g. "inter/InterVariable.woff2".
Rails.application.config.assets.paths << Rails.root.join("app/assets/fonts")

# Community theme screenshots are served as e.g. "banjo/screenshot.webp".
Rails.application.config.assets.paths << Rails.root.join("community_themes")
