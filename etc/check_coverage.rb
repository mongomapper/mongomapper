# Fails unless every line in an LCOV file is covered, listing the lines that
# are not. Used by CI on the merged report written by etc/merge_lcov.rb.
#
#   ruby etc/check_coverage.rb LCOV_FILE
abort "Usage: ruby #{$0} LCOV_FILE" unless ARGV.size == 1

report = ARGV.first
abort "Coverage report not found: #{report}" unless File.file?(report)

file      = nil
found     = 0
uncovered = []

File.foreach(report) do |record|
  case record
  when /\ASF:(.+)/
    file = $1
  when /\ADA:(\d+),(\d+)/
    found += 1
    uncovered << "#{file}:#{$1}" if $2.to_i.zero?
  end
end

abort "No line coverage found in #{report}" if found.zero?

# Round down, so that a single uncovered line is never shown as 100.00%.
hit     = found - uncovered.size
percent = (10_000 * hit / found) / 100.0
summary = format('Line coverage: %.2f%% (%d of %d lines)', percent, hit, found)

if uncovered.any?
  abort "#{summary}, expected 100%. Uncovered lines:\n  #{uncovered.join("\n  ")}"
end

puts summary
