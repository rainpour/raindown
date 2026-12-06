# frozen_string_literal: true

module Raindown
  module Bases
    # A base's filters: and: or: and not: holding statements like file.hasTag("book") or status == "reading".
    module Filter
      module_function

      def from(yaml)
        case yaml
        when nil then All.new([])
        when String then statement(yaml)
        when Hash then group(*yaml.first)
        else raise Unreadable, "Can't read #{yaml.inspect} in a base's filters"
        end
      end

      def group(key, filters)
        kind = { 'and' => All, 'or' => Any, 'not' => None }[key.to_s]
        raise Unreadable, "Can't read #{key}: in a base's filters" unless kind

        kind.new(Array(filters).map { from(it) })
      end

      def statement(text)
        return FileCheck.new(text) if text.strip.match?(FileCheck::PATTERN)
        return Comparison.new(text) if text.strip.match?(Comparison::PATTERN)

        raise Unreadable, "Can't read #{text.strip} in a base's filters yet"
      end

      # Every filter matches.
      class All
        def initialize(filters)
          @filters = filters
        end

        def match?(note)
          @filters.all? { it.match?(note) }
        end
      end

      # Any filter matches.
      class Any < All
        def match?(note)
          @filters.any? { it.match?(note) }
        end
      end

      # No filter matches.
      class None < All
        def match?(note)
          @filters.none? { it.match?(note) }
        end
      end

      # A check of the note's file like file.inFolder("Books") or !file.hasTag("draft").
      class FileCheck
        PATTERN = /\A(!)?file\.(inFolder|hasTag|hasLink|hasProperty)\((.*)\)\z/
        CHECKS = { 'inFolder' => :in_folder?, 'hasTag' => :tag?, 'hasLink' => :link?, 'hasProperty' => :property? }.freeze

        def initialize(text)
          negated, name, args = text.strip.match(PATTERN).captures
          @negated = !negated.nil?
          @check = CHECKS.fetch(name)
          @args = args.scan(/"([^"]*)"|'([^']*)'/).map { it.compact.first }
        end

        def match?(note)
          note.public_send(@check, *@args) != @negated
        end
      end

      # A property compared with a value like status == "reading" or rating >= 4.
      class Comparison
        PATTERN = /\A([\w.]+)\s*(==|!=|>=|<=|>|<)\s*(.+)\z/

        def initialize(text)
          @property, @operator, value = text.strip.match(PATTERN).captures
          @value = literal(value.strip, text)
        end

        def match?(note)
          actual = note.value(@property)
          return (actual == @value) == (@operator == '==') if %w[== !=].include?(@operator)
          return false unless actual.is_a?(@value.class) || (actual.is_a?(Numeric) && @value.is_a?(Numeric))

          actual.public_send(@operator, @value)
        end

        private

        def literal(value, text)
          return value[1..-2] if value.match?(/\A(["']).*\1\z/)
          return value == 'true' if %w[true false].include?(value)
          return Integer(value, exception: false) || Float(value) if value.match?(/\A-?\d+(\.\d+)?\z/)

          raise Unreadable, "Can't read #{text.strip} in a base's filters yet"
        end
      end
    end
  end
end
