module Html
  class ImageUnfurl < Transformation
    IMAGE_PATH = /\.(jpe?g|png|gif|webp|svg)\z/i
    HOSTNAME = /\A([a-z0-9-]+\.)+[a-z]{2,}\z/i

    def transform(html)
      document = Nokogiri::HTML.fragment(html)

      document.traverse do |node|
        href = node["href"]

        if node.text? && node.parent&.name != "a"
          URI.extract(node.content, [ "http", "https" ]).each do |url|
            if image_url?(url)
              replace_url_with_image(document, node, url)
            end
          end
        elsif node.name == "a" && href.present? && node.content.include?(href) && image_url?(href)
          replace_anchor_with_image(document, node)
        end
      end

      document.to_html
    end

    private

      def image_url?(url)
        uri = URI.parse(url)
        uri.is_a?(URI::HTTP) && uri.host.to_s.match?(HOSTNAME) && uri.path.match?(IMAGE_PATH)
      rescue URI::InvalidURIError
        false
      end

      def replace_url_with_image(document, node, url)
        img_node = Nokogiri::XML::Node.new "img", document
        img_node["src"] = url
        img_node["pagecord"] = "true"
        node.add_next_sibling(img_node)
        node.content = node.content.gsub(url, "")
      end

      def replace_anchor_with_image(document, node)
        img_node = Nokogiri::XML::Node.new "img", document
        img_node["src"] = node["href"]
        img_node["pagecord"] = "true"
        node.replace(img_node)
      end
  end
end
