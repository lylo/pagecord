require "test_helper"

class CustomDomainTest < ActiveSupport::TestCase
  def setup
    @blog = blogs(:joel)
  end

  test "find_by_domain_with_www_fallback should find exact match first" do
    @blog.update!(custom_domain: "example.org")

    result = Blog.find_by_domain_with_www_fallback("example.org")
    assert_equal @blog, result
  end

  test "find_by_domain_with_www_fallback should find www variant for root domain" do
    @blog.update!(custom_domain: "www.example.org")

    result = Blog.find_by_domain_with_www_fallback("example.org")
    assert_equal @blog, result
  end

  test "find_by_domain_with_www_fallback should find root variant for www domain" do
    @blog.update!(custom_domain: "example.org")

    result = Blog.find_by_domain_with_www_fallback("www.example.org")
    assert_equal @blog, result
  end

  test "find_by_domain_with_www_fallback should find root variant for www domain under a multi-part suffix" do
    @blog.update!(custom_domain: "example.com.br")

    result = Blog.find_by_domain_with_www_fallback("www.example.com.br")
    assert_equal @blog, result
  end

  test "find_by_domain_with_www_fallback should find www variant for root domain under a multi-part suffix" do
    @blog.update!(custom_domain: "www.example.co.uk")

    result = Blog.find_by_domain_with_www_fallback("example.co.uk")
    assert_equal @blog, result
  end

  test "find_by_domain_with_www_fallback should not check www variant for subdomains" do
    @blog.update!(custom_domain: "www.blog.example.org")

    result = Blog.find_by_domain_with_www_fallback("blog.example.org")
    assert_nil result
  end

  test "find_by_domain_with_www_fallback should not check root variant for non-www subdomains" do
    @blog.update!(custom_domain: "api.example.org")

    result = Blog.find_by_domain_with_www_fallback("www.api.example.org")
    assert_nil result
  end

  test "the www variant of another blog's domain is taken" do
    blogs(:annie).update!(custom_domain: "example.org")

    @blog.custom_domain = "WWW.example.org"

    assert_not @blog.valid?
    assert @blog.errors.of_kind?(:custom_domain, :taken)
  end

  test "the apex of another blog's www domain is taken" do
    blogs(:annie).update!(custom_domain: "www.example.co.uk")

    @blog.custom_domain = "example.co.uk"

    assert_not @blog.valid?
  end

  test "a discarded blog still holds its domain's www variant" do
    blogs(:annie).update!(custom_domain: "example.org")
    blogs(:annie).discard!

    @blog.custom_domain = "www.example.org"

    assert_not @blog.valid?
  end

  test "a blog can move between the apex and www of its own domain" do
    @blog.update!(custom_domain: "example.org")

    assert @blog.update(custom_domain: "www.example.org")
  end

  test "a subdomain beside another blog's subdomain is available" do
    blogs(:annie).update!(custom_domain: "blog.example.org")

    @blog.custom_domain = "www.blog.example.org"

    assert @blog.valid?
  end

  test "a domain another account released recently is reserved" do
    blogs(:annie).update!(custom_domain: "example.org")
    blogs(:annie).update!(custom_domain: nil)

    @blog.custom_domain = "www.example.org"

    assert_not @blog.valid?
    assert_match "used by another blog recently", @blog.errors[:custom_domain].first
  end

  test "a released domain is available once the reservation has passed" do
    blogs(:annie).update!(custom_domain: "example.org")
    blogs(:annie).update!(custom_domain: nil)

    travel CustomDomain::RELEASED_DOMAIN_RESERVATION + 1.day do
      @blog.custom_domain = "example.org"

      assert @blog.valid?
    end
  end

  test "the account that released a domain can use it on another of its blogs" do
    @blog.update!(custom_domain: "example.org")
    @blog.update!(custom_domain: nil)

    blogs(:joel_notes).custom_domain = "example.org"

    assert blogs(:joel_notes).valid?
  end

  test "the app domain and anything under it are restricted" do
    [ "pagecord.com", "someone.pagecord.com", "Someone.PageCord.com", "example.com", "someone.example.com" ].each do |domain|
      @blog.custom_domain = domain

      assert_not @blog.valid?, domain
      assert_includes @blog.errors[:custom_domain], "is restricted"
    end
  end

  test "a domain that only ends in the same letters as the app domain is allowed" do
    @blog.custom_domain = "notpagecord.com"

    assert @blog.valid?
  end

  test "find_by_domain_with_www_fallback should return nil for blank domain" do
    result = Blog.find_by_domain_with_www_fallback("")
    assert_nil result

    result = Blog.find_by_domain_with_www_fallback(nil)
    assert_nil result
  end

  test "find_by_domain_with_www_fallback should return nil when no match found" do
    result = Blog.find_by_domain_with_www_fallback("nonexistent.com")
    assert_nil result
  end

  test "find_by_domain_with_www_fallback should handle URLs with protocol" do
    @blog.update!(custom_domain: "example.org")

    result = Blog.find_by_domain_with_www_fallback("https://www.example.org")
    assert_equal @blog, result
  end
end
