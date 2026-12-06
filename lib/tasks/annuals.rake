namespace :annuals do
  desc "Compile an annual for every blog that qualifies, YEAR defaulting to this one"
  task compile: :environment do
    year = ENV.fetch("YEAR", Date.current.year).to_i
    blogs = Blog::Annual.candidates(year)

    blogs.find_each { Blogs::CompileAnnualJob.perform_later(it, year) }
    puts "Queued #{blogs.count} blogs for #{year}; those that qualify get an annual"
  end
end
