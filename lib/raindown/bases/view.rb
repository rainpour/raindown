# frozen_string_literal: true

require_relative 'note'

module Raindown
  module Bases
    # A base's view: its filters with the base's and its sort and limit and the columns it shows in order.
    class View
      def initialize(yaml, filters:, properties:)
        @yaml = yaml
        @filters = Filter::All.new([filters, Filter.from(yaml['filters'])])
        @properties = properties
      end

      # A table of its columns when it's a table with more than the note's name or else a link to each note.
      def markdown(pages)
        notes = notes(pages)
        return notes.map { "- #{it.link}" }.join("\n") unless table?

        rows = notes.map { |note| columns.map { cell(note, it) } }
        [columns.map { heading(it) }, columns.map { '---' }, *rows].map { "| #{it.join(' | ')} |" }.join("\n")
      end

      private

      def notes(pages)
        notes = sorted(pages.map { Note.new(it) }.select { @filters.match?(it) })
        @yaml['limit'] ? notes.first(@yaml['limit'].to_i) : notes
      end

      # By each of its sorts like { property: rating, direction: DESC } with notes without a value last.
      def sorted(notes)
        Array(@yaml['sort']).reverse.reduce(notes) { |sorting, sort| sorted_by(sorting, sort['property'].to_s, sort['direction']) }
      end

      def sorted_by(notes, property, direction)
        with, without = notes.partition { !it.value(property).nil? }
        ordered = with.sort_by.with_index { |note, index| [*sort_key(note.value(property)), index] }
        (direction.to_s.casecmp?('DESC') ? ordered.reverse : ordered) + without
      end

      def sort_key(value)
        value = value.to_time.to_f if value.is_a?(Date) || value.is_a?(Time)
        return [0, value, ''] if value.is_a?(Numeric)

        [1, 0, value.to_s]
      end

      def columns
        Array(@yaml['order']).map(&:to_s).reject { it.start_with?('formula.') }
      end

      def table?
        @yaml['type'].to_s == 'table' && columns.any? { it != 'file.name' }
      end

      def heading(column)
        @properties.dig(column, 'displayName') || @properties.dig(column.delete_prefix('note.'), 'displayName') ||
          column.delete_prefix('note.').delete_prefix('file.')
      end

      def cell(note, column)
        return note.link if column == 'file.name'

        Array(note.value(column)).map { shown(it) }.join(', ').gsub('|', '\|')
      end

      def shown(value)
        return value.strftime('%Y-%m-%d %H:%M') if value.is_a?(Time)

        value.to_s
      end
    end
  end
end
