class Blogs::CompileAnnualJob < ApplicationJob
  queue_as :default
  retry_on ActiveRecord::RecordNotUnique, attempts: 2

  def perform(blog, year)
    Blog::Annual.compile(blog, year)
  end
end
