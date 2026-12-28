#!/usr/bin/env ruby

# Blocks git commands that write to this repo or its worktrees, where GitButler
# is used instead. Other repos are left alone.

require "json"
require "open3"

WRITES = %w[ add commit checkout switch restore reset rebase merge cherry-pick stash ].freeze
WORD = /"[^"]*"|'[^']*'|[^\s;&|()"']+/
COMMAND = /(?:^|[;&|(`])\s*(?:(?:then|do|else|command|exec|env|sudo|time)\s+|\w+=(?:#{WORD})?\s+)*(?:cd\s+(?<cd>#{WORD})|(?:\S*\/)?git(?<options>(?:\s+(?:-[Cc]\s+(?:#{WORD})|-\S+))*)\s+(?<verb>[a-z-]+))/

def common_dir(dir)
  output, status = Open3.capture2e("git", "-C", dir, "rev-parse", "--path-format=absolute", "--git-common-dir")
  File.realpath(output.strip) if status.success?
rescue SystemCallError
  nil
end

def resolve(word, dir)
  path = word.delete("\"'").sub(/\A\$HOME(?=\/|\z)/, "~")
  File.expand_path(path, dir) unless path.include?("$") || path == "-"
end

input = JSON.parse($stdin.read)
command = input.dig("tool_input", "command").to_s
project = common_dir(ENV["CLAUDE_PROJECT_DIR"] || File.expand_path("../..", __dir__))
dir = input["cwd"]

command.to_enum(:scan, COMMAND).each do
  match = Regexp.last_match

  if match[:cd]
    dir = dir && resolve(match[:cd], dir)
  elsif WRITES.include?(match[:verb])
    target = match[:options].scan(/-C\s+(#{WORD})/).flatten.reduce(dir) { |from, word| from && resolve(word, from) }
    repo = target && common_dir(target)

    if repo.nil? || repo == project || match[:options].match?(/--(git-dir|work-tree)/)
      warn "git #{match[:verb]} is blocked in the Pagecord repo: use GitButler (but) instead. In another repo, cd to its full path first."
      exit 2
    end
  end
end
