class NotesConstraint
  Host = Struct.new(:request) { include CustomDomainRequest }

  def matches?(request)
    blog = if Host.new(request).custom_domain_request?
      Blog.find_by_domain_with_www_fallback(request.host)
    else
      Blog.kept.find_by(subdomain: request.subdomain)
    end
    return false unless blog&.accepts_notes?

    token = request.path_parameters[:token]
    token.nil? || blog.notes.exists?(token: token)
  end
end
