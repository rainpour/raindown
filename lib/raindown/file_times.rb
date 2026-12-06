# frozen_string_literal: true

module Raindown
  # Files' created and modified times an editor gave as its folders don't keep them like Obsidian's plugin's in WebAssembly.
  module FileTimes
    @given = {}

    module_function

    # Times by path as [created, modified] in milliseconds like JavaScript's.
    # A time that's missing is the other or the file's own.
    def give(times)
      times.each do |path, (created, modified)|
        next unless created || modified

        @given[path.to_s] = [created || modified, modified || created].map { Time.at(Rational(it, 1000)) }
      end
    end

    def created(path)
      @given.dig(path, 0) || File.birthtime(path)
    rescue NotImplementedError
      File.mtime(path)
    end

    def modified(path)
      @given.dig(path, 1) || File.mtime(path)
    end
  end
end
