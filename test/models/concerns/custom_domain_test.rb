require "test_helper"

class CustomDomainTest < ActiveSupport::TestCase
  def setup
    @blog = blogs(:joel)
  end

  test "find_by_domain_with_www_fallback should find exact match first" do
    @blog.update!(custom_domain: "example.com")

    result = Blog.find_by_domain_with_www_fallback("example.com")
    assert_equal @blog, result
  end

  test "find_by_domain_with_www_fallback should find www variant for root domain" do
    @blog.update!(custom_domain: "www.example.com")

    result = Blog.find_by_domain_with_www_fallback("example.com")
    assert_equal @blog, result
  end

  test "find_by_domain_with_www_fallback should find root variant for www domain" do
    @blog.update!(custom_domain: "example.com")

    result = Blog.find_by_domain_with_www_fallback("www.example.com")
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
    @blog.update!(custom_domain: "www.blog.example.com")

    result = Blog.find_by_domain_with_www_fallback("blog.example.com")
    assert_nil result
  end

  test "find_by_domain_with_www_fallback should not check root variant for non-www subdomains" do
    @blog.update!(custom_domain: "api.example.com")

    result = Blog.find_by_domain_with_www_fallback("www.api.example.com")
    assert_nil result
  end

  test "the www variant of another blog's domain is taken" do
    blogs(:annie).update!(custom_domain: "example.com")

    @blog.custom_domain = "WWW.example.com"

    assert_not @blog.valid?
    assert @blog.errors.of_kind?(:custom_domain, :taken)
  end

  test "the apex of another blog's www domain is taken" do
    blogs(:annie).update!(custom_domain: "www.example.co.uk")

    @blog.custom_domain = "example.co.uk"

    assert_not @blog.valid?
  end

  test "a discarded blog still holds its domain's www variant" do
    blogs(:annie).update!(custom_domain: "example.com")
    blogs(:annie).discard!

    @blog.custom_domain = "www.example.com"

    assert_not @blog.valid?
  end

  test "a blog can move between the apex and www of its own domain" do
    @blog.update!(custom_domain: "example.com")

    assert @blog.update(custom_domain: "www.example.com")
  end

  test "a subdomain beside another blog's subdomain is available" do
    blogs(:annie).update!(custom_domain: "blog.example.com")

    @blog.custom_domain = "www.blog.example.com"

    assert @blog.valid?
  end

  test "a domain another account released recently is reserved" do
    blogs(:annie).update!(custom_domain: "example.com")
    blogs(:annie).update!(custom_domain: nil)

    @blog.custom_domain = "www.example.com"

    assert_not @blog.valid?
    assert_match "used by another blog recently", @blog.errors[:custom_domain].first
  end

  test "a released domain is available once the reservation has passed" do
    blogs(:annie).update!(custom_domain: "example.com")
    blogs(:annie).update!(custom_domain: nil)

    travel CustomDomain::RELEASED_DOMAIN_RESERVATION + 1.day do
      @blog.custom_domain = "example.com"

      assert @blog.valid?
    end
  end

  test "the account that released a domain can use it on another of its blogs" do
    @blog.update!(custom_domain: "example.com")
    @blog.update!(custom_domain: nil)

    blogs(:joel_notes).custom_domain = "example.com"

    assert blogs(:joel_notes).valid?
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
    @blog.update!(custom_domain: "example.com")

    result = Blog.find_by_domain_with_www_fallback("https://www.example.com")
    assert_equal @blog, result
  end
end
