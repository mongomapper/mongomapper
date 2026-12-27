# frozen_string_literal: true

# Runs the block in a forked child process, and fails the current example if the
# block raises there (a failed expectation included).
#
# This is for branches which are picked while a file in lib/ is being loaded.
# Loading the file again redefines methods and constants, which the fork keeps
# away from the other specs. Ruby also drops the coverage recorded for a file
# when it is loaded again, so SimpleCov is given the coverage of the child as a
# separate result, which it merges into that of the parent.
#
# Message expectations (should_receive) aren't verified in the child. The
# connection of the parent must not be used in the child either.
#
# Needs Process.fork, which JRuby doesn't have.
module ForkedProcess
  def self.supported?
    Process.respond_to?(:fork)
  end

  def in_forked_process(name)
    reader, writer = IO.pipe
    writer.binmode

    pid = fork do
      begin
        reader.close
        begin
          yield
        rescue Exception => e
          writer.write("#{e.class}: #{e.message}\n#{Array(e.backtrace).first(10).join("\n")}")
        end
        ForkedProcess.store_coverage(name)
        writer.write('done') if e.nil?
      rescue Exception => e
        writer.write("#{e.class}: #{e.message}")
      ensure
        writer.close
        # Skip the at_exit handlers, which belong to the parent.
        exit!(0)
      end
    end

    writer.close
    output = reader.read
    reader.close
    Process.wait(pid)
    raise "Failed in the forked process: #{output}" unless output == 'done'
  end

  def self.store_coverage(name)
    return unless defined?(SimpleCov) && defined?(Coverage) && Coverage.running?

    SimpleCov.command_name("#{SimpleCov.command_name} (#{name})")
    SimpleCov.result
  end

  # Loads a file again, relative to lib/, without the warnings about constants
  # and methods which are already defined.
  def reload_lib_file(path)
    silence_warnings { load File.expand_path("../../../lib/#{path}", __FILE__) }
  end
end
