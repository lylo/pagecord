class Bluesky
  class Error < StandardError; end

  HOST = "https://bsky.social"
  CHARACTER_LIMIT = 300
  IMAGE_LIMIT = 950.kilobytes
  TAG_LIMIT = 8
  TIMEOUT = 10

  def initialize(handle:, app_password:)
    @handle = handle
    @app_password = app_password
  end

  def verify
    session
    true
  end

  # Returns the web address of the new post.
  def post(text:, links: [], images: [], card: nil, tags: [], language: nil)
    record = { "$type" => "app.bsky.feed.post", text: text, createdAt: Time.current.iso8601 }
    record[:facets] = links.map { |link| link_facet(link) } if links.any?
    record[:tags] = tags.first(TAG_LIMIT) if tags.any?
    record[:langs] = [ language ] if language
    record[:embed] = images_embed(images) if images.any?
    record[:embed] ||= external_embed(card) if card

    created = call("com.atproto.repo.createRecord", repo: session["did"], collection: "app.bsky.feed.post", record: record)
    "https://bsky.app/profile/#{session["handle"]}/post/#{created["uri"].split("/").last}"
  end

  private
    def session
      @session ||= call("com.atproto.server.createSession", authenticated: false, identifier: @handle, password: @app_password)
    end

    def link_facet(link)
      { index: { byteStart: link[:from], byteEnd: link[:to] }, features: [ { "$type" => "app.bsky.richtext.facet#link", uri: link[:uri] } ] }
    end

    def images_embed(images)
      {
        "$type" => "app.bsky.embed.images",
        images: images.map do |image|
          { alt: image[:alt], image: upload(image[:data], image[:content_type]), aspectRatio: image.slice(:width, :height) }
        end
      }
    end

    def external_embed(card)
      external = card.slice(:uri, :title, :description)
      external[:thumb] = thumbnail(card[:image_url]) if card[:image_url]

      { "$type" => "app.bsky.embed.external", external: external.compact }
    end

    def thumbnail(image_url)
      image = HTTParty.get(image_url, timeout: TIMEOUT)
      upload(image.body, image.content_type) if image.success? && image.body.bytesize <= IMAGE_LIMIT
    rescue Error, HTTParty::Error, Timeout::Error, SocketError
      nil
    end

    def upload(data, content_type)
      request("com.atproto.repo.uploadBlob", body: data, headers: authorization.merge("Content-Type" => content_type))["blob"]
    end

    def call(method, authenticated: true, **params)
      headers = { "Content-Type" => "application/json" }
      headers.merge!(authorization) if authenticated

      request(method, body: params.to_json, headers: headers)
    end

    def request(method, body:, headers:)
      response = HTTParty.post("#{HOST}/xrpc/#{method}", body: body, headers: headers, timeout: TIMEOUT)
      raise Error, error_message(response) unless response.success?

      response.parsed_response
    rescue HTTParty::Error, Timeout::Error, SocketError
      raise Error, "Bluesky couldn't be reached. Try again in a few minutes."
    end

    def authorization
      { "Authorization" => "Bearer #{session["accessJwt"]}" }
    end

    def error_message(response)
      if response.code == 401
        "Bluesky didn't accept that handle and app password."
      else
        response.parsed_response.try(:[], "message").presence || "Bluesky returned an error (#{response.code})."
      end
    end
end
