# Merges line coverage from several LCOV files into one, summing the hit counts
# of each line. Used by CI to upload a single report to Coveralls.
#
#   ruby etc/merge_lcov.rb OUTPUT INPUT...
output, *inputs = ARGV
abort "Usage: ruby #{$0} OUTPUT INPUT..." if inputs.empty?

# An unmatched shell glob is passed literally, e.g. when no job stored coverage.
missing = inputs.reject { |input| File.file?(input) }
abort "Coverage reports not found: #{missing.join(', ')}" if missing.any?

# { source file => { line number => hits } }
files = Hash.new { |hash, file| hash[file] = Hash.new(0) }

inputs.each do |input|
  lines = nil
  File.foreach(input) do |record|
    case record
    when /\ASF:(?:\.\/)?(.+)/   then lines = files[$1]
    when /\ADA:(\d+),(\d+)/     then lines[$1.to_i] += $2.to_i
    when /\Aend_of_record/      then lines = nil
    end
  end
end

found = files.values.map(&:size).inject(0, :+)
hit   = files.values.map { |lines| lines.values.count { |hits| hits > 0 } }.inject(0, :+)
abort "No line coverage found in #{inputs.join(', ')}" if found.zero?

File.open(output, 'w') do |f|
  files.sort.each do |file, lines|
    f.puts "SF:#{file}"
    lines.sort.each { |number, hits| f.puts "DA:#{number},#{hits}" }
    f.puts "LF:#{lines.size}"
    f.puts "LH:#{lines.values.count { |hits| hits > 0 }}"
    f.puts "end_of_record"
  end
end

puts format('Merged %d reports into %s: %d of %d lines covered (%.2f%%)',
            inputs.size, output, hit, found, 100.0 * hit / found)
