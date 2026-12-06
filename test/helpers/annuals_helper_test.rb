require "test_helper"

class AnnualsHelperTest < ActionView::TestCase
  test "big numbers step down in size as they get longer" do
    assert_equal "annual-big", annual_big_number(935)[/class="([^"]+)"/, 1]
    assert_equal "annual-big annual-big-medium", annual_big_number(192_000)[/class="([^"]+)"/, 1]
    assert_equal "annual-big annual-big-small", annual_big_number(1_234_567)[/class="([^"]+)"/, 1]
  end
end
