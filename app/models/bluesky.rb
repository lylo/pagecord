class Bluesky
  class Error < StandardError; end
  class Unauthorized < Error; end
  class Refused < Error; end

  HOST = "https://bsky.social"
  CHARACTER_LIMIT = 300
  IMAGE_LIMIT = 950.kilobytes
  TAG_LIMIT = 8
  TAG_LENGTH = 64
  TIMEOUT = 10
  UNREACHABLE = [ HTTParty::Error, Timeout::Error, SocketError, SystemCallError, IOError, OpenSSL::SSL::SSLError, Net::ProtocolError, Net::HTTPBadResponse, Zlib::Error, JSON::ParserError ]
  KEY_ALPHABET = "234567abcdefghijklmnopqrstuvwxyz"
  UNREACHABLE_MESSAGE = "Bluesky couldn't be reached. Try again in a few minutes."

  # A post's record key, which Bluesky calls a TID: a time in microseconds and a 10-bit sequence, in 13 characters.
  def self.record_key(time, sequence)
    value = (time.to_i * 1_000_000 + time.usec) << 10 | sequence % 1024
    12.downto(0).map { |place| KEY_ALPHABET[(value >> (5 * place)) & 31] }.join
  end

  def initialize(identifier:, app_password:)
    @identifier = identifier
    @app_password = app_password
  end

  def did
    session["did"]
  end

  def handle
    session["handle"]
  end

  # Returns the web address of the post. Posting twice with one key makes one post.
  def post(key:, text:, links: [], images: [], card: nil, tags: [], language: nil)
    unless posted?(key)
      record = { "$type" => "app.bsky.feed.post", text: text, createdAt: Time.current.iso8601 }
      record[:facets] = links.map { |link| link_facet(link) } if links.any?
      tags = tags.select { it.grapheme_clusters.size <= TAG_LENGTH }.first(TAG_LIMIT)
      record[:tags] = tags if tags.any?
      record[:langs] = [ language ] if language
      record[:embed] = images_embed(images) if images.any?
      record[:embed] ||= external_embed(card) if card

      call("com.atproto.repo.createRecord", repo: did, collection: "app.bsky.feed.post", rkey: key, record: record)
    end

    "https://bsky.app/profile/#{did}/post/#{key}"
  end

  private
    def session
      @session ||= call("com.atproto.server.createSession", authenticated: false, identifier: @identifier, password: @app_password)
    end

    def posted?(key)
      response = HTTParty.get("#{HOST}/xrpc/com.atproto.repo.getRecord", query: { repo: did, collection: "app.bsky.feed.post", rkey: key }, timeout: TIMEOUT)
      return response.success? if response.success? || response.code == 400

      raise Error, UNREACHABLE_MESSAGE
    rescue *UNREACHABLE
      raise Error, UNREACHABLE_MESSAGE
    end

    def link_facet(link)
      { index: { byteStart: link[:from], byteEnd: link[:to] }, features: [ { "$type" => "app.bsky.richtext.facet#link", uri: link[:uri] } ] }
    end

    def images_embed(images)
      {
        "$type" => "app.bsky.embed.images",
        images: images.map do |image|
          { alt: image[:alt].to_s, image: upload(image), aspectRatio: image.slice(:width, :height) }
        end
      }
    end

    def external_embed(card)
      external = card.slice(:uri, :title, :description)
      external[:thumb] = upload(card[:image]) if card[:image]

      { "$type" => "app.bsky.embed.external", external: external }
    end

    def upload(image)
      request("com.atproto.repo.uploadBlob", body: image[:data], headers: authorization.merge("Content-Type" => image[:content_type]))["blob"]
    end

    def call(method, authenticated: true, **params)
      headers = { "Content-Type" => "application/json" }
      headers.merge!(authorization) if authenticated

      request(method, body: params.to_json, headers: headers)
    end

    def request(method, body:, headers:)
      response = HTTParty.post("#{HOST}/xrpc/#{method}", body: body, headers: headers, timeout: TIMEOUT)
      return response.parsed_response if response.success?

      Rails.logger.warn "Bluesky refused #{method} with #{response.code}: #{response.body.to_s.truncate(500)}"
      raise refusal(response.code)
    rescue *UNREACHABLE
      raise Error, UNREACHABLE_MESSAGE
    end

    def authorization
      { "Authorization" => "Bearer #{session["accessJwt"]}" }
    end

    def refusal(code)
      case code
      when 401 then Unauthorized.new("Bluesky didn't accept that handle and app password.")
      when 429 then Error.new("Bluesky is busy with this account. Try again later.")
      when 400..499 then Refused.new("Bluesky didn't accept this post.")
      else Error.new(UNREACHABLE_MESSAGE)
      end
    end
end
