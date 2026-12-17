module BlueskyStubs
  APP_PASSWORD = "abcd-efgh-ijkl-mnop"
  SHARED_URL = "https://bsky.app/profile/did:plc:joel/post/3n4utzr3rr72v"

  def stub_bluesky_account(handle: "joel.bsky.social")
    Bluesky.any_instance.stubs(:session).returns("did" => "did:plc:joel", "handle" => handle, "accessJwt" => "token")
    Bluesky.any_instance.stubs(:posted?).returns(false)
  end

  def connect_bluesky(blog)
    stub_bluesky_account
    blog.user.update!(features: [ "syndication" ])
    blog.syndication_targets.create!(service: "bluesky", handle: "@Joel.bsky.social", secret: APP_PASSWORD)
  end

  def uploaded_image(file = "space.jpg")
    ActiveStorage::Blob.create_and_upload!(io: file_fixture(file).open, filename: file, content_type: "image/jpeg")
  end
end
