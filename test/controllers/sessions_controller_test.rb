require "test_helper"

class SessionsControllerTest < ActionDispatch::IntegrationTest
  include AuthenticatedTest

  test "should show log in page" do
    get login_url
    assert_response :success
    assert_select "input[name='user[subdomain]']"
    assert_select "input[name='user[email]']"
  end

  test "should show the password log in page" do
    get login_url(mode: :password)
    assert_response :success
    assert_select "input[name='user[password]'][type=password]"
    assert_select "a[href=?]", new_password_reset_path
  end

  test "should send verification email for valid credentials" do
    user = users(:joel)

    assert_emails 1 do
      post sessions_url, params: { user: { subdomain: user.blog.subdomain, email: user.email }, rendered_at: signed_rendered_at }
    end

    assert_redirected_to sessions_thanks_path
  end

  test "should send verification email for valid credentials with whitespace" do
    user = users(:joel)

    assert_emails 1 do
      post sessions_url, params: { user: { subdomain: "#{user.blog.subdomain} ", email: "#{user.email} " }, rendered_at: signed_rendered_at }
    end

    assert_redirected_to sessions_thanks_path
  end

  test "should send verification email for valid credentials regardless of case" do
    user = users(:joel)

    assert_emails 1 do
      post sessions_url, params: { user: { subdomain: user.blog.subdomain.upcase, email: user.email.upcase }, rendered_at: signed_rendered_at }
    end

    assert_redirected_to sessions_thanks_path
  end

  test "should not send verification email for invalid credentials" do
    assert_emails 0 do
      post sessions_url, params: { user: { subdomain: "nope", email: "nope@nope.com" }, rendered_at: signed_rendered_at }
    end

    assert_redirected_to sessions_thanks_path
  end

  test "email login for a discarded user shows the account closed page without sending" do
    user = users(:joel)
    subdomain = user.blog.subdomain
    user.discard!

    assert_no_emails do
      post sessions_url, params: { user: { subdomain: subdomain, email: user.email }, rendered_at: signed_rendered_at }
    end

    assert_redirected_to sessions_closed_path
  end

  test "should show account closed page" do
    get sessions_closed_url
    assert_response :success
  end

  test "should destroy session" do
    delete logout_url
    assert_redirected_to root_path
  end

  # Nilling the keys left the pre-login session identifier valid, which is the
  # shape session fixation relies on.
  test "logging out issues a new session" do
    login_as users(:joel)
    original = session.id

    delete logout_url

    assert_not_equal original, session.id
    assert_nil session[:user_id]
  end

  test "should redirect to app root if already logged in" do
    login_as users(:joel)

    get login_url
    assert_redirected_to app_root_path
  end

  test "login with correct password" do
    user = users(:joel)
    user.update!(password: "TestPass1234", password_confirmation: "TestPass1234")

    post sessions_url, params: {
      user: { subdomain: user.blog.subdomain, password: "TestPass1234" },
      rendered_at: signed_rendered_at
    }

    assert_redirected_to app_root_path
    assert_equal user.id, session[:user_id]
  end

  test "login session cookie is scoped to the app host" do
    user = users(:joel)
    user.update!(password: "TestPass1234", password_confirmation: "TestPass1234")

    post sessions_url, params: {
      user: { subdomain: user.blog.subdomain, password: "TestPass1234" },
      rendered_at: signed_rendered_at
    }

    key = Rails.application.config.session_options[:key]
    session_cookie = set_cookie_headers.grep(/\A#{Regexp.escape(key)}=/).join("\n")

    assert session_cookie.present?
    assert_no_match(/;\s*domain=/i, session_cookie)
  end

  test "signing in rotates the session so a planted session id cannot be reused" do
    user = users(:joel)
    user.update!(password: "TestPass1234", password_confirmation: "TestPass1234")

    get root_url, params: { utm_source: "reddit" }
    planted = session.id.to_s
    assert_not_predicate planted, :blank?

    post sessions_url, params: {
      user: { subdomain: user.blog.subdomain, password: "TestPass1234" },
      rendered_at: signed_rendered_at
    }

    assert_equal user.id, session[:user_id]
    assert_not_equal planted, session.id.to_s
  end

  test "signup attribution is capped so it cannot fill the session cookie" do
    get root_url, params: { utm_source: "r" * 3000 }

    assert_equal 100, session[:signup_attribution]["utm_source"].length
  end

  test "signing in keeps signup attribution across the session reset" do
    user = users(:joel)
    user.update!(password: "TestPass1234", password_confirmation: "TestPass1234")

    get root_url, params: { utm_source: "reddit", utm_campaign: "obsidian_blog" }
    assert_equal "reddit", session[:signup_attribution]["utm_source"]

    post sessions_url, params: {
      user: { subdomain: user.blog.subdomain, password: "TestPass1234" },
      rendered_at: signed_rendered_at
    }

    assert_equal user.id, session[:user_id]
    assert_equal "reddit", session[:signup_attribution]["utm_source"]
  end

  test "password login selects the matching blog" do
    user = users(:joel)
    second_blog = blogs(:joel_notes)
    user.update!(password: "TestPass1234", password_confirmation: "TestPass1234")

    post sessions_url, params: {
      user: { subdomain: second_blog.subdomain, password: "TestPass1234" },
      rendered_at: signed_rendered_at
    }

    assert_redirected_to app_root_path
    assert_equal user.id, session[:user_id]
    assert_equal second_blog.id, session[:current_blog_id]
  end

  test "email login verification defaults to first blog" do
    user = users(:joel)
    second_blog = blogs(:joel_notes)

    assert_emails 1 do
      post sessions_url, params: {
        user: { subdomain: second_blog.subdomain, email: user.email },
        rendered_at: signed_rendered_at
      }
    end
    get ActionMailer::Base.deliveries.last.text_part.body.to_s[%r{http\S+/verify/\S+}]

    assert_redirected_to app_posts_path
    assert_equal user.id, session[:user_id]
    assert_nil session[:current_blog_id]
  end

  test "login with password does not authenticate unverified user" do
    user = users(:elliot)
    user.update!(password: "TestPass1234", password_confirmation: "TestPass1234")

    assert_no_emails do
      post sessions_url, params: {
        user: { subdomain: user.blog.subdomain, password: "TestPass1234" },
        rendered_at: signed_rendered_at
      }
    end

    assert_response :unprocessable_entity
    assert_nil session[:user_id]
  end

  test "login with wrong password" do
    user = users(:joel)
    user.update!(password: "TestPass1234", password_confirmation: "TestPass1234")

    post sessions_url, params: {
      user: { subdomain: user.blog.subdomain, password: "wrongpassword" },
      rendered_at: signed_rendered_at
    }

    assert_response :unprocessable_entity
    assert_nil session[:user_id]
  end

  private

    def set_cookie_headers
      Array(response.headers["Set-Cookie"]).flat_map { |header| header.to_s.split("\n") }
    end
end
