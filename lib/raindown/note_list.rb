# frozen_string_literal: true

require_relative 'list'

module Raindown
  # The node behind List: which lists notes like list: does but only for tags like List: folder: projects.
  # A List: without tags or with text before them is prose like "List:" over a shopping list and is left as it is.
  class NoteList < List
    def initialize(prose = nil, order: nil, **tags)
      @prose = prose
      super(order:, **tags)
    end

    def rewrite(metadata: NoMetadata, written: [])
      return written.map(&:chomp).join("\n") if @prose || @tags.empty?

      super(metadata:)
    end

    def render(metadata: NoMetadata)
      Raindown.commonmark(rewrite(metadata:))
    end
  end
end
