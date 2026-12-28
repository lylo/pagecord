class Post::Photo
  ICON_SIZE = 200

  attr_reader :post, :blob

  # Every photo in the posts' content, in the order it appears. Action Text's
  # attachables would resolve one blob per photo; this finds them all at once.
  def self.in(posts)
    nodes = posts.flat_map { |post| nodes_in(post).map { |blob_id, node| [ post, blob_id, node ] } }
    blobs = ActiveStorage::Blob.where(id: nodes.map(&:second)).index_by(&:id)

    nodes.filter_map { |post, blob_id, node| new(post, blobs[blob_id], node) if blobs[blob_id] }.select(&:displayable?)
  end

  def self.nodes_in(post)
    return [] if post.content.body.blank?

    post.content.body.fragment.find_all("#{ActionText::Attachment.tag_name}[sgid]").filter_map do |node|
      gid = SignedGlobalID.parse(node["sgid"], for: ActionText::Attachable::LOCATOR_NAME)
      [ gid.model_id.to_i, node ] if gid&.model_name == "ActiveStorage::Blob"
    end.uniq(&:first)
  end
  private_class_method :nodes_in

  def initialize(post, blob, node)
    @post = post
    @blob = blob
    @node = node
  end

  def alt
    @node["alt"].presence || @node["caption"].presence || post.display_title
  end

  def displayable?
    blob.image? && !icon?
  end

  private

    def icon?
      width, height = blob.metadata.values_at("width", "height")
      width.present? && height.present? && width <= ICON_SIZE && height <= ICON_SIZE
    end
end
