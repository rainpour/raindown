# frozen_string_literal: true

require 'date'

module Raindown
  module Bases
    # How a base's filters work out values: comparing and shifting dates and the methods of text and lists.
    module Values
      DURATION = /\A\s*(\d+)\s*(y|years?|M|months?|w|weeks?|d|days?|h|hours?|m|minutes?|s|seconds?)\s*\z/
      SECONDS = { 'w' => 604_800, 'd' => 86_400, 'h' => 3600, 'm' => 60, 's' => 1 }.freeze
      METHODS = %w[contains containsAll containsAny startsWith endsWith isEmpty lower].freeze
      ISO_DATE = /\A\d{4}-\d{2}-\d{2}\z/

      module_function

      def truthy?(value)
        [nil, false, 0, '', []].none? { it == value }
      end

      def apply(operator, left, right)
        case operator
        when '&&' then truthy?(left) && truthy?(right)
        when '||' then truthy?(left) || truthy?(right)
        when '==' then same?(left, right)
        when '!=' then !same?(left, right)
        when '+', '-' then shifted(operator, left, right)
        else compared(operator, left, right)
        end
      end

      def same?(left, right)
        left, right = comparable(left, right)
        left == right
      end

      def compared(operator, left, right)
        left, right = comparable(left, right)
        return false unless (left.is_a?(Numeric) && right.is_a?(Numeric)) || (!left.nil? && left.instance_of?(right.class))

        left.public_send(operator, right)
      end

      # Dates and times and ISO text compared as times when either side is a date or time.
      def comparable(left, right)
        return [left, right] unless [left, right].any? { it.is_a?(Date) || it.is_a?(Time) }

        [timed(left), timed(right)]
      end

      def timed(value)
        value = date(value) if value.is_a?(String) && value.match?(/\A\d{4}-\d{2}-\d{2}/)
        return value.to_time if value.is_a?(Date) || value.is_a?(Time)

        value
      end

      # The date or time in text like 2025-01-01 or 2025-01-01 12:00:00.
      def date(text)
        return Date.iso8601(text) if text.match?(ISO_DATE)

        Time.new(text.sub('T', ' '))
      rescue ArgumentError
        nil
      end

      # A date or time moved by a duration like "1 week" or numbers added or text joined.
      def shifted(operator, left, right)
        return moved(left, right, operator) if (left.is_a?(Date) || left.is_a?(Time)) && right.to_s.match?(DURATION)
        return left.public_send(operator, right) if left.is_a?(Numeric) && right.is_a?(Numeric)

        "#{left}#{right}" if operator == '+' && left.is_a?(String)
      end

      def moved(moment, duration, operator)
        amount, unit = duration.match(DURATION).captures
        amount = amount.to_i
        amount = -amount if operator == '-'
        return months(moment, amount * 12) if unit.start_with?('y')
        return months(moment, amount) if unit.start_with?('M', 'mo')

        seconds(moment, SECONDS.fetch(unit[0]) * amount)
      end

      # Whole days keep a date a date.
      def seconds(moment, count)
        return moment + (count / 86_400) if moment.is_a?(Date) && (count % 86_400).zero?

        moment.to_time + count
      end

      def months(moment, count)
        day = moment.to_date >> count
        return day if moment.is_a?(Date)

        Time.new(day.year, day.month, day.day, moment.hour, moment.min, moment.sec)
      end

      # A method like file.path.contains("Books/") or file.tags.containsAny("book", "film").
      def called(name, value, args)
        case name
        when 'contains' then contains?(value, args.first)
        when 'containsAll' then args.all? { contains?(value, it) }
        when 'containsAny' then args.any? { contains?(value, it) }
        when 'startsWith' then value.to_s.start_with?(args.first.to_s)
        when 'endsWith' then value.to_s.end_with?(args.first.to_s)
        when 'isEmpty' then !truthy?(value)
        when 'lower' then value.to_s.downcase
        end
      end

      # Lists like tags match whole items with or without a # and text matches any part.
      def contains?(value, part)
        return value.any? { it.to_s.delete_prefix('#') == part.to_s.delete_prefix('#') } if value.is_a?(Array)

        value.to_s.include?(part.to_s)
      end
    end
  end
end
