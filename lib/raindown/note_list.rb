# frozen_string_literal: true

require_relative 'list'
require_relative 'problem'

module Raindown
  # The node behind List: which lists notes like list: does but only for tags like List: folder: projects.
  # A List: without tags or with text before them is prose like "List:" over a shopping list and is left as it is.
  # List: [[Books.base]] writes out a base's first view and List: [[Books.base#Reading]] its view named Reading.
  class NoteList < List
    BASE = /\A!?\[\[([^\[\]|#\n]+\.base)(?:#([^\[\]|\n]+))?(?:\|[^\[\]\n]*)?\]\]\z/i

    def initialize(prose = nil, order: nil, **tags)
      @prose = prose
      @base_name, @view_name = prose.to_s.strip.match(BASE)&.captures
      super(order:, **tags)
    end

    def rewrite(metadata: NoMetadata, written: [])
      return base_markdown(metadata) if @base_name
      return written.map(&:chomp).join("\n") if @prose || @tags.empty?

      super(metadata:)
    end

    def render(metadata: NoMetadata)
      Raindown.commonmark(rewrite(metadata:))
    end

    private

    def base_markdown(metadata)
      require_relative 'bases/base'
      base = Bases::Base.find(@base_name, root: metadata.root) if metadata.respond_to?(:root)
      return Problem.alert("Can't find the base #{@base_name}") unless base

      view = base.view(@view_name)
      return Problem.alert("Can't find the view #{@view_name} in #{@base_name}") unless view

      view.markdown(metadata.list)
    rescue Bases::Unreadable, Psych::Exception => e
      Problem.alert(e.message)
    end
  end
end
