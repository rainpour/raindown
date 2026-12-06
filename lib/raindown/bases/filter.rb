# frozen_string_literal: true

require_relative 'expression'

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
        Expression.new(text)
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
    end
  end
end
