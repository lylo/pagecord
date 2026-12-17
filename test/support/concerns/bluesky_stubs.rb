module BlueskyStubs
  APP_PASSWORD = "abcd-efgh-ijkl-mnop"
  POST_URL = %r{\Ahttps://bsky.app/profile/joel.bsky.social/post/[2-7a-z]{13}\z}

  def stub_bluesky_account(handle: "joel.bsky.social")
    Bluesky.any_instance.stubs(:session).returns("did" => "did:plc:joel", "handle" => handle, "accessJwt" => "token")
    Bluesky.any_instance.stubs(:posted?).returns(false)
  end

  def connect_bluesky(blog)
    stub_bluesky_account
    blog.user.update!(features: [ "sharing" ])
    blog.social_accounts.create!(platform: :bluesky, handle: "@Joel.bsky.social", secret: APP_PASSWORD)
  end

  def uploaded_image(file = "space.jpg")
    ActiveStorage::Blob.create_and_upload!(io: file_fixture(file).open, filename: file, content_type: "image/jpeg")
  end
end
