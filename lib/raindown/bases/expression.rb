# frozen_string_literal: true

require_relative 'tokens'
require_relative 'values'

module Raindown
  module Bases
    # A filter statement like file.hasTag("book") or file.mtime > now() - "1 week" read once into a lambda of a note.
    class Expression
      CHECKS = { 'inFolder' => :in_folder?, 'hasTag' => :tag?, 'hasLink' => :link?, 'hasProperty' => :property? }.freeze
      FIELDS = %w[name basename path folder ext size ctime mtime tags].freeze

      def initialize(text)
        @text = text.strip
        @tokens = Tokens.read(@text) || unreadable
        @evaluate = disjunction
        unreadable unless @tokens.empty?
      end

      def match?(note)
        Values.truthy?(@evaluate.call(note))
      end

      private

      def take(operator)
        @tokens.shift if @tokens.first == [:operator, operator]
      end

      def name
        (@tokens.shift if @tokens.first&.first == :name)&.last || unreadable
      end

      # Each operand joined by any of the operators from left to right.
      def chained(operators, operand)
        left = send(operand)
        while (operator = operators.find { take(it) })
          left = joined(operator, left, send(operand))
        end
        left
      end

      def joined(operator, left, right)
        ->(note) { Values.apply(operator, left.call(note), right.call(note)) }
      end

      def disjunction = chained(%w[||], :conjunction)
      def conjunction = chained(%w[&&], :comparison)
      def comparison = chained(%w[== != >= <= > <], :sum)
      def sum = chained(%w[+ -], :unary)

      def unary
        return negated(unary) if take('!')

        methods(primary)
      end

      def negated(operand)
        ->(note) { !Values.truthy?(operand.call(note)) }
      end

      def primary
        kind, value = @tokens.shift || unreadable
        return ->(_) { value } if kind == :value
        return grouped if [kind, value] == [:operator, '(']
        return unreadable unless kind == :name

        named(value)
      end

      def grouped
        disjunction.tap { take(')') || unreadable }
      end

      def named(text)
        case text
        when 'true', 'false' then ->(_) { text == 'true' }
        when 'now' then called { Time.now }
        when 'today' then called { Date.today }
        when 'date' then called { |args| Values.date(args.first.to_s) }
        when 'file' then file_member
        when 'note' then property(take('.') && name)
        when 'formula', 'this' then unreadable
        else property(text)
        end
      end

      def property(text)
        ->(note) { note.value(text) }
      end

      # A global function like now() or date("2025-01-01") whose arguments are worked out for each note.
      def called(&function)
        args = arguments
        ->(note) { function.call(args.map { it.call(note) }) }
      end

      def file_member
        member = take('.') && name
        if CHECKS.key?(member)
          args = arguments
          return ->(note) { note.public_send(CHECKS[member], *args.map { it.call(note) }) }
        end
        return unreadable unless FIELDS.include?(member)

        property("file.#{member}")
      end

      # Methods called on a value like .contains("x") one after another.
      def methods(value)
        while take('.')
          method = name
          unreadable unless Values::METHODS.include?(method)
          value = method_call(method, value, arguments)
        end
        value
      end

      def method_call(method, value, args)
        ->(note) { Values.called(method, value.call(note), args.map { it.call(note) }) }
      end

      def arguments
        take('(') || unreadable
        found = []
        until take(')')
          found << disjunction
          take(',') || @tokens.first == [:operator, ')'] || unreadable
        end
        found
      end

      def unreadable
        raise Unreadable, "Can't read #{@text} in a base's filters yet"
      end
    end
  end
end
