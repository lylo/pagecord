# The host that picks a blog and builds every URL comes from the Host header alone.
class TrustedHost
  def initialize(app)
    @app = app
  end

  def call(env)
    env.delete("HTTP_X_FORWARDED_HOST")
    env.delete("HTTP_X_FORWARDED_PORT")
    env["HTTP_HOST"] = env["HTTP_HOST"].sub(/:\d+\z/, "") if env["HTTP_HOST"] && env["HTTP_X_FORWARDED_PROTO"] == "https"

    @app.call(env)
  end
end
